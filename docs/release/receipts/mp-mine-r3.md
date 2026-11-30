# mp-mine r3: tab 我的 against the MP (`pages/member/index/index` and the member subpackages)

- **Branch:** `mp/r3-mine`, cut from `origin/ui/combined-r7`.
- **Brief:** `design/handoff-r2:docs/briefs/round3-1127.md`, row mp-mine.
- **Source of truth:** `origin/mp-source:chengyinhub-xcx`. The root page mounts `subpackageMember/components/cy/profile` (`viewer="self"`).
- **Not done:** nothing was compiled, and no simulator run was made. Merchant rows are still gated and the merchant code is unchanged. The story-flow theme was not touched, and nothing was deployed.

## Gates (last run, on the final commit)

| Gate | Result |
|---|---|
| `tools/generate_project.py` | no project change |
| `tools/check_scaffold.py` | PASS |
| `tools/check_a11y_lint.py` | PASS, 0 new |
| `tools/contract_ratchet.py --check` | 52 failing, baseline 52 (after the combined-r7 merge), **new 0**, fixed 0 |
| `tools/check_design_consistency.py` | PASS (raw font 0, tracking 0) |

One contract pin needed care. `test_w2_04_orders` requires the literal `ProfileOrderSourceDetailSections(order: order)`, so the new section slots are passed through `.mpSlots(...)` and that call text is unchanged. The test was not edited.

## Root page: MP `cy-profile` (self, player) → `App/AccountView.swift` (Passport tab root)

| MP section, top to bottom | Native before | Difference | Fixed? |
|---|---|---|---|
| Identity header: avatar (edit), name, level badge, `Lv.N 城市探索者`, city, `连续探索` | `MemberIdentityCardSection` | Same content | — |
| 好友 / 关注 / 粉丝 row, hidden on one's own page when all three are 0 (1121 N5) | Always shown | Extra row at 0/0/0 | **Fixed.** It hides only for three known zeros. Unknown values still show "—" (`MemberHomeHeader.swift`). |
| Primary 票夹 button | Same (`member.card.tickets`) | — | — |
| Tabs 我的 · 帖文 · 成就 · 关于 (`TAB_LABELS`) | One long Form with no tabs, and sections in a different order | Structure | **Fixed.** A segmented `Picker` (`cyAdaptiveSegmented`, `account.mine.tabs`) uses the same keys as the public profile tabs. 帖文 only appears when the community bundle is injected, matching MP `communityReadable()`. |
| 我的 → 我的订单 | Orders section | Same place | Moved to the 我的 tab |
| 我的 → 我的项目 (preview + 管理全部) | Missing on Passport (it lived only in Settings) | Missing | **Fixed.** `ProfileSelfProjectsEntry` is the same preview the public 我的 tab uses. |
| 我的 → 视频悬赏 | `MPParityAccountLinks` | Was after 当前权益 | Moved to after the projects |
| 我的 → 我的资产 (账户余额 → earnings) and 通行证与礼品 | Assets section. On Passport the Wallet row was hidden in favour of a circle button. | Wallet entry was in the wrong place | **Fixed.** The Wallet row now shows on every host, under 我的资产. |
| 成就 → points, 总积分排名, 收集册 (勋章 / 邮票 / 藏品) | Passport overview with Wallet/Messages capsules, then the 收集册 section | The capsules were extra | **Fixed.** `showsActions: false` removes them. Messages stays in the toolbar entry. The stamps, badges and 收集册 now sit on 成就. |
| 关于 → 个人介绍 (编辑) / 兴趣标签 (添加兴趣) / 加入时间 | Only links | Missing | **Fixed.** New `MemberAboutSection` reads the identity card's own `/api/user/info` snapshot, so there is no second request. One new key: `member.about.addInterest`. |
| 关于 → 探索与更多 (我的优惠券, 邀请好友), 当前权益 | Collection links, then benefits | Same order | Moved to 关于 |
| (Settings-only in the MP) teams, guide, location share, complaint, report history, support | Spread through the page | Extra | **Fixed (continue).** Removed from 我的. Settings (`SettingsView.swift`, MP `pages/shezhi` order) already had 城瘾玩法 and 投诉建议. 个人位置共享 now follows 隐私与定位, and 我的举报 follows 我的申诉 (MP `appeal-mine` is modelled on `report-mine`). Teams and 客服工单 have no MP 我的/设置 row, so they sit with the app-only rows after 关于. The entry ids are now `settings.personalLocationShare`, `settings.reportMine` and `settings.teams`. `tools/check_personal_location_share.py` and `test_social_guide_templates` now read `SettingsView.swift`. |

## Subpages

The audit of 14 member subpackage pages was done read-only, and every change below was checked against the MP `.wxml`.

| MP page | Native view | Difference | Fixed? |
|---|---|---|---|
| `mycanyu` (我的参与) | `PlayerJourneyViews.swift` `ParticipationHistoryView` | 查看报名凭证 showed on every row; MP shows it only when `voucherAvailable` | **Fixed** (`row.id > 0`) |
| `mycanyu` | same | Filter tabs showed while signed out; MP keeps them behind the login gate | **Fixed** |
| `myinvite` (邀请记录) | `SocialInviteHistoryView.swift` | The hero showed even with no invitees; MP shows it only when `groups.length` | **Fixed** |
| `myinvite` | `Localizable.xcstrings` | `profile.inviteRewards.heroPending` zh-Hans was the English "Syncing" | **Fixed** (待同步) |
| `report-mine` (我的举报) | `SquareReportProgressView.swift` | Chips showed while loading, on error and on 全部-empty | **Fixed.** Filtered-empty still keeps the chips. |
| `report-mine` | same | The stage tag was a line above the title; MP puts it at the end of the title line | **Fixed** |
| `invoice/index` (我的发票) | `InvoiceLaunchHistoryView.swift` | The state and recovery banners were above the tabs; MP puts the tabs first | **Fixed** |
| `coupon-wallet` | `AccountCollectionCouponsView.swift` | The status badge was above the name; MP puts it at the end of the name line | **Fixed** |
| `points-history` (积分明细) | `WalletCommerceViews.swift` ledger row | The after-balance was in the left column; MP puts it under the delta | **Fixed** |
| `signup` (票夹) | `TicketWalletView.swift` | The empty state had no 去探索 | **Fixed.** Uses the existing `onExplore`. New key: `ticketWallet.emptyExplore`. |
| `appeal-mine` (我的申诉) | `MemberScoreAppealListView.swift` | 账号信誉 showed only after a clean load and had no chevron | **Fixed.** It shows whenever it is known, with a chevron. |
| `orderinfo` (订单详情) | `ProfileOrdersView.swift` + `ProfileOrderSourceDetailSections.swift` | Team, 商家消息 and 发票 were out of MP order | **Fixed.** The order is now team → 订单进度 → 商家消息 → 支付信息 → 发票 → 报名人 → 凭证. |
| `order` (我的订单) | `ProfileOrdersView` | Pending rows show 查看详情 rather than 立即支付; `pendingPayAmount` is not decoded | **Fixed (continue).** Core `ProfileOrder.pendingPayAmount` is `payableAmount` on `registrationStatus == 1`, as in MP OR-021. The 待付款 line uses it and hides when it is nil. Under the card, pending rows show 取消订单 (`.bordered`) and 立即支付 (`.borderedProminent`). Both open the existing reviewed `OrderLifecycleView` sheet. They show only when `cardPayNowShown` (payment switch on, which is the 11-26 owner decision) and a reviewed writer is mounted. Otherwise the 查看详情 pill stays. |
| `order` | same | The filter is hidden when there are no orders; MP always shows the tabs | **Fixed (continue).** `ProfileOrderFilterSection` sits above the empty state. The UI test `testTrueEmptyIsNotFilteredEmpty` asserts the picker. |
| `coupon/coupon` | `CouponManagementView` | The title reads 我发布的优惠券; MP says 优惠券 | Not done. This is a publisher/merchant-scoped screen, which is out of scope. |
| `coupon-wallet` | same | The shop line comes after the dates; MP puts it before | **Fixed (continue).** Order is now head → description → shop address → dates → code footer. The line shows when `shopAddress` is present and draws the address only, as MP `wallet-card__shop` does. The 导航 capsule is re-anchored with a custom `VerticalAlignment.couponShopLine` guide set on the shop line. Its default is the view's own centre, so without propagation it would sit at the card's vertical centre. This needs a simulator look. The 44 pt bottom spacer is gone. |
| `market/passes` | `PassMarketViews.swift` | The pass-order row drops `time` under the amount; the gift row has no `name` | **Fixed (continue).** The 通行证订单 row shows `time` under the amount. Core `PlatformPassGift.productID` (`productId`) and `name(nameByID:)` mirror MP `giftRow`. The gift title is name, else state, and the state moves to the sub line. |
| `tixianjilu`, `orient-score`, `character`, `complaint` | various | Already matched, or covered by the `mp-prme` receipt | — |
| `signup` | `TicketWalletView` | No avatar → 我的 button; no inline QR flip deck | Not done. This is a deliberate layout (NAT-12). |

## Re-scan of the remaining subpackageMember pages (continue)

Three read-only audits compared each page with the MP `.wxml` and `.js`, and I checked every finding below before acting on it. `free-explore` is covered by the `mp-journey-r3` receipt.

| MP page | Native view | Fixed now | Left (needs Core/network, or is gated) |
|---|---|---|---|
| `invoice-detail` | `InvoiceLaunchDetailView.swift` | Issuing-group tag reads 开具中 (new key `detailTag.issuing`). The non-MP big amount is removed from the status card. 抬头类型 hides when empty, and anything other than COMPANY reads 个人. | No skeleton while the detail loads. The shared pending banner is described below. |
| `invoice-apply` | `InvoiceLaunchApplyView.swift` | 已选订单 reads 「N 笔」 (new key `selectedCountValue %lld`). The bottom bar no longer repeats 总计. | The bar hides instead of disabling (Core `showsApplyAction`). Pending copy is in the top banner rather than in the bar. A confirmed 查询结果 and a successful submit do not go back to 我的发票. Unknown refusal codes drop the server `msg` (Core `InvoiceLaunchIssue`). |
| `invoice-titles` | `InvoiceLaunchTitlesView.swift` | — | The not-found copy should be 暂未查到这次保存. Add is hidden instead of disabled. There is no empty state while a save is pending. A failed delete ignores the server `msg`. |
| `invoice-title-edit` | `InvoiceLaunchTitleEditor.swift` | The masked-tax line and the 必填 footer are removed, so the form ends at 设为默认 as in the MP. | 保存 is hidden instead of disabled. There is no 重试 or server `msg` on a failed save. The query does not resend. The page does not re-read titles on open. |
| all four invoice pages | `InvoiceLaunchPresentation.swift` | — | **Shared:** one `model.unresolved` flag stands for any pending write. A pending apply therefore shows its banner on the title pages and blocks title writes (MP never blocks delete). This needs the coordinator keyed by `pending.kind` (Core `InvoiceLaunchCoordinator`). |
| `coupon-qr` | `CouponCodeView.swift` | The non-MP 出示给商家扫码核销 line and the 出示核销码不代表已核销 footer are removed. The name/description card shows only on the used, expired and revoked results. | Every error reads one fixed message where the MP gives the specific `errMsg`. Revoked (410) and signed-out have no 重试. The poll-error sub-line is missing. All of these need the coordinator to carry the reason. |
| `mycanyuinfo` | `PlayerJourneyViews.swift` `ParticipationDetailView` | Sections are in MP order: title and badges → cover → node / 接待时间 → 自由探索权益 → 角色卡 → 定向成绩 → 核销 stats → template → rules. The non-MP 参与日程 block is removed (contract test updated), along with the 核销进度 and 规则说明 headers. The cover is its own row, not a left thumbnail. | The countdown has no hours and no 活动 noun (Core `ProfileParticipationSchedule`). Unknown counts read — where the MP reads 0. 核验扫码, 取消参与 and 联系客服 are list rows, not the footer bar, and 取消参与 has no in-place cancel write. There is no 链接已失效 state for 403/404. 去修改 stays behind the merchant gate. |
| `report-detail` | `MemberReportProgressDetailView.swift` | The privacy line is inside the head card. 提交申诉 and 申诉已受理 come after the timeline. The evidence-count row is removed. 提交于 hides when the time is unknown. | The unknown-stage hint is missing. Timeline items should read 进入「stage」. A refresh clears the content (Core coordinator keeps no previous detail). There are no 403 or missing-param states. The appeal sheet has an extra 再试一次. |
| `market/pass` | `PassMarketViews.swift` | The non-MP 首次使用时激活 block is removed. | The 自己用 / 送给好友 tabs never show (`giftAllowed` is not decoded). There is no `/product/quote`: no cash or points rows and no requote state. Group/school products use a separate checkout panel. The error always says 重试. The guest bar is not shown for every product. These are purchase-adjacent and gated. |
| `market/gift` | `PassMarketViews.swift`, `MPParityKit.swift` | — | A guest sees a sign-in wall where the MP shows the gift and asks for login on 领取. In code mode there is a 兑换码 headline, a dead end for guests, the error does not clear while typing, and there is no hero icon. |
| `market/membership` | `PassMembershipViews.swift` | The facts list shows without plans. The 购买须知 header and the repeated buy label are removed. | A guest gets 加载失败, because Core `overview(token:)` requires a token. `validToText` is not decoded. The plan tag is not limited to 年卡 / 月卡. The no-channel copy differs (gated). |
| `market/pass-order` | `PassMarketViews.swift` | — | Refund terms are fixed text rather than read from `/api/platform-pass` `terms`. An empty reason disables 提交 instead of showing 请填写退款原因. |
| `market/library` | `PassMembershipViews.swift` | The card's top row (¥0 可玩, city) is now above the title, as in the MP. | There is no 城 mark and there are no tag chips (`PassLibraryCard` does not carry `tags`). Error copy is fixed (the server `msg` needs Core). |

## Coordinator visual check (14:13 UTC) — structure restored (continue 2)

The 14:13 build rendered `--design-fixture d2-me`. That fixture (`App/DesignFixtures/D2Fixtures.swift` `D2MeFixture`) still drew the bare identity card and then 当前权益, with no tabs. The identity card itself also carried the 积分 hero and the 连续打卡天数 row on every host.

| MP `cy/profile/index.wxml`, top to bottom | Native now | Fixed? |
|---|---|---|
| Large title 我的 (OWNER RULE 2), settings top-right | `.cyRootHeader(.mine)` in `AccountView` and now in the fixture (the fixture was an inline `account.title`) | **Fixed** (fixture) |
| Identity card: avatar (pen), name, role/level, city | `MemberIdentityCardSection` | — |
| 好友 / 关注 / 粉丝 (hidden at 0/0/0) | Same | — |
| `pc-actions`: [开始探索] [票夹] same size, both primary, then [···] | New `actionRow`: two `.borderedProminent` buttons with `maxWidth: .infinity`, then a `.bordered` `Menu` (···: 公开主页, 编辑资料). It stacks at accessibility sizes. 开始探索 = `onOpenGuideDestination(.roam)` (MP `onPrimaryCta` → `goRoam`). | **Fixed.** New keys: `member.card.startExplore`, `member.card.more`. |
| Tabs 项目 / 帖文 / 成就 / 关于 | Segmented `Picker` (`account.mine.tabs`). The first tab now reads 项目 (`account.mine.tab.projects`), so it no longer repeats the 我的 title. MP `TAB_LABELS.projects` is 我的; the wxml block is `TAB · 项目`, and the coordinator asked for 项目. | **Fixed** |
| 积分 + 连续打卡 inside the card | `showsMetrics: false` removes them from the card | **Fixed** |
| 成就 head: 积分 (→ 积分明细) + 如何获取积分, then 总积分排名 (累计打卡, → 成长中心) | New `MemberAchievementMetricsSection`: 积分 (→ ledger), 如何获取积分 (→ 积分任务 sheet), 连续打卡天数, 累计打卡, then the 成长中心 row, which moved here from 收集册. After that come stamps/badges and 收集册. | **Fixed** |
| 项目 → 我的资产: 账户余额 (P-49: ¥0, never "—") | The wallet row is now `LabeledContent` 账户余额 · ¥0.00, reading the card's `/api/user/info` snapshot (no new request) | **Fixed** |
| 关于 → 当前权益 | `MemberBenefitsSection` stays on 关于 only | — (fixture now shows it under 关于, not under the card) |

The fixture can open a tab with `-d2MeTab achievements` or `-d2MeTab about`. It shows 项目 · 成就 · 关于, because 帖文 needs the community bundle.

**MP note:** in the current wxml the self-player view hides 开始探索 (`(isSelf && isMerchantView)`) and the ··· (`!isSelf`), while `onPrimaryCta` still routes self → `goRoam`. The row follows the coordinator check. If the owner wants the literal current wxml, drop `onStartExplore`/`moreMenu` and it falls back to the single 票夹.

Gates: generate_project (no change), check_scaffold PASS, a11y lint 0 new, design consistency PASS (0 raw font, 0 tracking), missing string keys 0, contract ratchet 52/52 with **new 0**.

### Re-scan of 项目 (continue 2)

| MP `cy/profile` 项目 | Native before | Fixed? |
|---|---|---|
| 我的订单 → 我的项目 → 视频悬赏 → 我的资产 → 通行证与礼品 | 我的发票, 我的参与/已完成 and the host-tip/redeem/landing section sat between 订单 and 我的资产 | **Fixed.** `MPParityAccountLinks(part:)` splits into `.bounty` (promo / 视频悬赏, before 我的资产) and `.extras` (app-only rows, after it). The app-only rows (我的参与, creator rows on the legacy host, extras) now follow the MP sections. |
| 我的发票 is a 设置 row (MP `shezhi.js:221` → `invoice/index`) | Duplicated on 我的 | **Fixed.** Removed from 我的; Settings keeps `SettingsInvoiceEntry`. |

### Re-scan of 关于 (continue 2)

| MP `cy/profile` 关于 (wxml:498-560) | Native before | Fixed? |
|---|---|---|
| 个人介绍 → 兴趣标签 → (探索作品) → 加入时间 → 探索与更多 (我的优惠券, 邀请好友) → 当前权益 | The 公开主页/关注列表/编辑资料 section and the local cover sat before 探索与更多, and 邀请好友 came after 当前权益 | **Fixed.** Order is now `MemberAboutSection` → `AccountCollectionAccountLinks` (优惠券…) → 邀请好友 / 邀请人 → `MemberBenefitsSection` → app-only rows (公开主页, 关注列表, 编辑资料, cover, messages/clubs/player code, private home, sign-out). |

## Not done / next

- 探索作品 images on 关于: **blocked.** `NativeMediaGalleryEntry` with no reader falls back to `RetainedPublicImageReader()`, which is disabled and origin-gated by design, and the session has no approved case-picture reader (`ProfileEditView` gets `caseImageReader: nil` too). Enabling one is an appsec/config decision, not a layout fix.
- Simulator look needed: the `d2-me` fixture (`-d2MeTab achievements|about`) and the ··· `Menu` inside a `Form` row next to two `.borderedProminent` buttons.

## Strings

`docs/port/strings/mp-mine-r3.json` is merged into `Resources/Localizable.xcstrings`:
- `member.about.addInterest` (Add interests / 添加兴趣)
- `ticketWallet.emptyExplore` (Explore / 去探索)
- `profile.inviteRewards.heroPending` (zh-Hans changed to 待同步)

## Continue 3 (re-arm after the 15:09 check): Not-done rows from the subpage re-scan

Merged `origin/ui/combined-r7` (clean). The 我的 structure from the 14:13 check was already in place (tabs 项目/帖文/成就/关于, [开始探索][票夹][···], 积分/打卡 in 成就, 当前权益 in 关于), so this pass works the re-scan's Not done rows that need only view changes.

| MP page | Native view | MP says | Fixed now |
|---|---|---|---|
| `invoice-titles` | `InvoiceLaunchTitlesView.swift` | Footer 新增发票抬头 shows once loaded and is `disabled` while a save is pending or writing | **Fixed.** Shows on `facts.showsAdd`, disabled on `!facts.canAdd`. |
| `invoice-titles` (+ shared state section) | `InvoiceLaunchPresentation.swift` `InvoiceLaunchStateSection` | A missed title recheck: toast 暂未查到这次保存, and the inline error stays 上次保存结果未确认 · 确认前请勿修改抬头 · 查询结果 | **Fixed.** A title save that was not found reads 暂未查到这次保存 with the 确认前请勿修改抬头 line and keeps 查询结果. Apply/cancel keep 暂未查到这次申请 · 再查一次. New key `titleSave.notFound` in `InvoiceLaunchUI.xcstrings`. |
| `invoice-title-edit` | `InvoiceLaunchTitleEditor.swift` | 保存 stays and is `disabled="{{!canSubmit \|\| titlePending}}"`, loading while writing | **Fixed.** The toolbar 保存 stays while a save is unconfirmed and is disabled on pending, busy or invalid input. |
| `invoice-detail` | `InvoiceLaunchDetailView.swift` | `cy-skeleton type="form-section" count="2"` while the detail loads | **Fixed.** Two `CYSkeleton(.formSection)` sections (system redacted placeholder) until the detail arrives. |
| `market/pass-order` | `PassMarketViews.swift` `PassOrderRefusedWrites` | 提交申请 is always tappable; an empty reason answers 请填写退款原因 | **Fixed.** No longer disabled. An empty submit shows 请填写退款原因 in the footer (red, cleared on typing). |
| `market/gift` | `MPParityKit.swift` `.gift` route | A guest sees 好友送你一份通行证 · 领取; 领取 asks to sign in (`ensureLoginFor`) | **Fixed.** Guests get `PassGiftClaimView` in the ready state and 领取 opens sign-in. The separate sign-in wall is gone (`mp.gift.signIn` is now unused). |
| `mycanyuinfo` | `PlayerJourneyViews.swift` | Unknown order stats read 0 | **Kept, on purpose.** Core `ParticipationDetail.pendingText` documents "unknown statistics stay an em dash" and `test_w2_04_participation` pins it. A literal 0 still reads 0. Owner call if 0 is wanted. |
| `points-history` | `WalletCommerceViews.swift` `WalletLedgerView` | No 积分任务 row on the page; first load is `cy-skeleton type="list" count="3"` | **Fixed.** The 积分任务 link is gone from 积分明细 (如何获取积分 stays on 成就). First load shows three `CYSkeleton(.row)` placeholders. The balance hero stays: it is the zoom target from 成就 → 积分 (motion, not a section). |
| `market/membership` | `MPParityPassSession.swift` `MPParityPassMembershipModel`, Core `PlatformPass.overview` | The page loads `/api/platform-pass` for a guest too; only 购买 asks to log in | **Fixed.** `overview(token:)` takes `String?` (the shared `get` already sends no auth header for nil), and a guest reads the plans instead of 加载失败. The buy label stays gated. |
| `market/gift?mode=code` (兑换码) | `PassMarketViews.swift` `PlatformCodeRedeemPage` | `gf-hero`: gift icon (check when claimed, dimmed on error), `codeTitle` under it only when set; typing clears the error | **Fixed.** Hero section with `gift.fill` / `checkmark.circle.fill`, no default 兑换码 headline (the nav title says it), and the result line clears on typing. Guest dead end is still open: Core `ChannelRedeemSource.status(token:)` needs a token. |
| `report-detail` | `MemberReportProgressDetailView.swift` | `eventTitle`: 举报已提交 / 已提交申诉, else 进入「stage」, else 进度更新; an unknown stage hints 状态暂时无法识别，请稍后刷新 | **Fixed.** Timeline rows read 进入「调查中」 etc. (no separate stage sub-line), and the head card always shows a hint, with the unknown-stage copy for unrecognised stages. New keys in `MemberReportProgress.xcstrings`: `report.timeline.entered`, `report.stageHint.UNKNOWN`. |
| `market/library` | `PassMembershipViews.swift` `PassLibraryCardView`, `MPParityPassSession.libraryCard` | `lb-card__tags` under the data line | **Fixed.** Core already decoded `tags`; the card now carries them and shows one secondary footnote line (native r2: no capsules). The 城 logo mark is not added: the kind line (城市定向 / 自由探索) already names it. |

Still open from the re-scan table (need Core/coordinator work or are gated): invoice shared pending keyed by kind and the apply bar (Core `showsApplyAction` hides it while unresolved, pinned by `InvoiceLaunchApplyPageTests`), server `msg` passthrough (titles delete, coupon-qr), pass `giftAllowed`/quote, the 兑换码 guest path (Core `ChannelRedeemSource.status(token:)`), report-detail refresh/403/missing-param states (Core coordinator), participation countdown/footer bar.

## Continue 4 (coordinator sweeps 16:37 en-US and 16:53 zh-Hans)

Merged `origin/ui/combined-r7` (clean, 93 commits).

| Check | MP / brief | Native view | Fixed now |
|---|---|---|---|
| 16:37 `d2-me` en: **Start exploring** wraps into four lines inside the button | `pc-actions` [开始探索][票夹][···] one row; brief: one-line capsule labels, stack when the row does not fit | `App/MemberHomeHeader.swift` `actionRow` | **Fixed.** Labels are `.lineLimit(1)`; the row is a `ViewThatFits(in: .horizontal)` of the HStack and a VStack fallback (accessibility sizes always stack). Buttons stay `.borderedProminent` / `.bordered`, `.controlSize(.large)`. Needs a simulator look at 375 pt en. |
| 16:37 / 16:53: Me tabs show Projects / Achievements / About, **推文 (Posts) missing** | `TAB_LABELS` projects · posts · achievements · about; posts shows when `communityReadable()` | `AccountView` already shows 帖文 when the community bundle is injected (MP gate). The `d2-me` fixture hard-coded three tabs. | **Fixed (fixture).** `D2MeFixture` shows all four tabs (community-readable, as the MP normally is). 帖文 renders the MP `cy-empty` 还没有帖文 as a `ContentUnavailableView` (existing key `club.tab.feed.empty`: 还没有帖文 / No posts yet). `-d2MeTab posts` opens it. |
| 16:53 `e5b-badge-wall` zh: English badge names / conditions, raw `2026-10-01` | 收集册 → 徽章墙 (`badge-wall`) | `App/DesignFixtures/E5bFixtures.swift`, `App/ObjectBadgeViews.swift` `meta` | **Fixed.** Fixture names and unlock conditions follow the UI language. The obtained date reads 2026年10月1日 in zh (`Date.FormatStyle(date: .long)`, fixed UTC civil day, no literal CJK); other locales keep `LocaleDisplay.civil` (Oct 1, 2026). |

The real 我的 帖文 tab content (`SquareMineAccountLinks`: 我的帖文 / 我的收藏 rows) is still links rather than the MP inline post feed with the composer; that needs the author-posts reader mounted on Passport (`ProfileAuthorPostsSection` + `OwnProfileComposerHost`, as the public profile does). **Done in continue 5** (below).

Gates (continue 4, commit 403e13b0c): generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, check_l10n adds no CJK literal in my files, contract ratchet 52/52 **new 0** (a run overlapping a second ratchet showed 14–21 spurious catalog failures; the solo rerun and plain combined-r7 are both 52/0).

## Continue 5 (hourly re-arm)

Merged `origin/ui/combined-r7` (clean). The 17:24 sweep for mp-mine shows only the launch logo (coordinator: taken under load, ignore), so no new visual rows.

| MP page | Native view | MP says | Fixed now |
|---|---|---|---|
| `cy/profile` `TAB · 推文` (wxml 259-285) | `App/AccountView.swift` `postsTabSections` | Self: composer (发帖文 · 有什么新鲜好玩的分享吗？) → `cy-error` 帖文加载失败 · 重试 / `cy-empty` 还没有帖文 → own posts as the shared post card → own club posts | **Fixed.** 帖文 now mounts the same parts as the public profile's own-posts tab, in MP order: `OwnProfileComposerHost` (own account only) → `ProfileAuthorPostsSection` (`session.socialAccountReader` + `session.squareReader`; its own loading / error + 重试 / empty / load-more states) → `OwnProfileClubPostsSection` (MP `loadMyClubPosts`). The 我的帖文 / 我的收藏 full-list links stay after the feed (app-only). Tab still shows only with the community bundle (MP `communityReadable()`). No new strings. |
| `mycanyuinfo` → `scene-member-participation-detail` `cyinfobottom` (wxml 118-148) | `App/PlayerJourneyViews.swift` `ParticipationDetailView` | Fixed bottom bar: 开始游戏 → 取消参与 (`canCancel`) → 去修改 (`needModify`) → 联系客服 (`showContactService`) | **Fixed.** 取消参与 and 联系客服 moved from list rows into the existing `.safeAreaInset(.bottom)` bar, in MP order, as `.cySecondary(fullWidth:)` under the one `.cyPrimary` 开始游戏 (P3). Both keep their ids (`playerJourney.orderLifecycle`, `playerJourney.support`), so `testParticipationSupportStaysInSheetAndReturnsBeforeClose` still finds them. The app-only 订单进度 row stays in the list when cancelling is not open. 核验扫码 stays next to the 待核销/已核销 cells (same `showOrderStats` switch); in-place cancel write is still open (needs Core). Simulator look needed: bar height with three buttons. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52/52 **new 0**.

## Continue 6 (coordinator sweep 18:15 UTC, build 95b4643ab)

Merged `origin/ui/combined-r7` (clean). Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg` (d2-me, e4-member, e4-self-medals, e4-settings, e4-tickets).

| Sweep row | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `e4-tickets`: app quits right after launch (shot = iOS home screen) | Fix first, add a test that the fixture resolves | `App/TicketWalletFixtureSupport.swift`, `App/DesignFixtures/E1TicketFixtures.swift` | **Fixed.** `TicketWalletView` (and its detail and companion card) read `@EnvironmentObject AppSession`; the fixture hosts injected none, which is a launch-time crash. Both hosts now own a `@StateObject AppSession()` and inject it (the pattern other fixtures use). New UI test `Tests/AppUITests/Fixture_e4_ticketsTests.swift` launches `--design-fixture e4-tickets` in en and zh-Hans, waits for a `ticketWallet.row.*` and asserts the app is still `runningForeground`. |
| e4-* fixtures render dark while d2-me renders light | Fixtures must not force a colour scheme; player follows the system (`ThemeDomain.player.forcedColorScheme == nil`) | `App/DesignFixtures/DesignFixtureRegistry.swift` `wrap`, `E1TicketHolderFixture` | **Fixed.** `.preferredColorScheme(.dark)` removed from the e4 `wrap` and the e1 ticket-holder fixture. Other lanes' `wrapPlayer`/`wrapMerchant` (t5) are not mine and are listed below. |
| d2-me en: card buttons truncate ("Star…", "Tick…") | P22: one row of two equal single-line buttons + ···, stack when it does not fit | `App/MemberHomeHeader.swift` `actionRow` | **Fixed.** In the measured HStack each label is `.fixedSize(horizontal: true, vertical: false)`, so `ViewThatFits` sees the real one-line width and picks the stacked VStack instead of shrinking the labels. The VStack fallback keeps flexible labels. Needs a simulator look at 375 pt en. |
| e4-member: "Points —" | MP `pc-achievement-metrics` is `wx:if="{{profileMetricState === 'ready'}}"` | `App/MemberHomeHeader.swift` header `assets` and `MemberAchievementMetricsSection` | **Fixed.** The 积分 block hides while points are unknown (the ¥ column still shows when known). On 成就, 积分 / 连续打卡天数 / 累计打卡 each show only once known; the 成长中心 row stays. |
| e4-self-medals (public profile): "Relationship ? —" | The MP self page has no relationship line; other members carry it on 关注 | `App/SocialPublicProfileView.swift` | **Fixed.** The 关注关系 row shows only for another member, read-only, with a known `isFollowed`. The `?` unknown variant is gone (`social.relationshipUnknown` now unused). |
| e4-self-medals: "— Friends / Following / Followers" | MP `pc-stats` hides on one's own page at 0/0/0 (1121 N5) | same | **Fixed.** New `showsCounters(_:)`: hidden while all three are unknown, and on one's own page at three known zeros. |
| e4-settings: "Become a club host" is centred blue text above normal icon rows | One row pattern: icon + title + chevron (OWNER RULE 2) | `App/SettingsAccountEntries.swift` | **Fixed.** The button row is `Label` + `Spacer` + tertiary chevron in `.primary`, the same as the Settings search-result button rows; it shows a `ProgressView` in place of the chevron while `POST /api/club/my` is in flight. Id `settings.becomeClubHost` unchanged. |

Not changed, needs a look: the d2-me tab picker shows the menu fallback ("Profile section · Projects") in English, because four segments with "Achievements" do not fit at 375 pt and `cyAdaptiveSegmented` falls back to the system menu picker. Shortening the MP copy is not an option. An owner/ds-consistency call is needed if a scrolling tab strip is wanted instead.

### For other lanes
- mp-club: `d4-badges`, `d4-stamps` quitting at launch is likely the same cause: check those hosts for a view with `@EnvironmentObject AppSession` and no injection.
- ds-consistency: `DesignFixtureRegistry.wrapPlayer` (t5 fixtures) still forces `.dark`, and `wrapMerchant` forces `.light`.

## Continue 7 (hourly re-arm, sweep 18:54 UTC build 1300a48db)

Merged `origin/ui/combined-r7` (clean). The 18:54 sweep was built before Continue 6 landed (9ae58daa8 is not in 1300a48db), so the d2-me truncation (en "Star…" and now also zh "开…"), "Points —", "Relationship ? —", "— Friends" and the centred club-host row in `sheet-en.jpg` / `sheet-zh-Hans.jpg` are the pre-fix state; they need the next sweep to confirm. New this pass, from the same sheets:

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `zh-Hans-ia-passport.jpg`: badge rail reads "Night Owl / First Roam / Market" in the Chinese UI; the page renders dark while d2-me is light; inline title on a tab root | Fixture data in the launch language (16:53 sweep rule for e5b); fixtures follow the system appearance (18:15); tab root = large top-left title (OWNER RULE 2) | `App/DesignFixtures/IAFixtures.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed.** New `iaFixtureText(en, zh)` (same rule as e5b `tt`) for the ia-passport / ia-passport-ax5 badge names (夜猫子 / 第一次漫游 / 菜场常客); `.preferredColorScheme(.dark)` removed; the title goes through the shared `.cyRootHeader(.mine, titleKey: "tabBar.passport")` (large, the typography lint's tab-root rule). |
| `zh-Hans-e4-tickets.jpg`: card date reads raw `2030-04-20` | MP `subpackageMember/signup/index.js` writes dates as「M月D日」, never the raw server string | `App/TicketWalletView.swift` `TicketWalletRow.participateDateText` | **Fixed.** A `yyyy-MM-dd…` participate date is read as a Beijing calendar day and shown with `Date.FormatStyle(date: .abbreviated)` in the user's locale (2030年4月20日 / Apr 20, 2030); anything else stays as sent. The ticket titles ("Sample exploration ticket") are Core synthetic server data and stay. |
| `zh-Hans-e4-member.jpg`: nav title reads "Member fixture" (English, inline) in the Chinese UI | Tab root = large top-left title, both languages (OWNER RULE 2) | `App/MemberHomeFixture.swift` `MemberHomeFixtureHost` | **Fixed.** `.cyRootHeader(.mine)` (我的 / Me, large). The fixture still hosts only the identity card + 当前权益 (a component host for UI tests); the full MP order is shown by `d2-me`. |

Gates (this pass): generate_project no change, check_scaffold run, a11y lint PASS 0 new, contract ratchet 52 failing / baseline 52 / **new 0**, design consistency PASS, typography lint PASS.

### For other lanes
- ds-consistency / fixture owners: `tools/check_design_fixture_release_exclusion.py` already fails on `origin/ui/combined-r7` (audit list is missing `CityDiceFixture`, `CityFixtureMonopoly`, `CityKit*`, `D2MeFixture`, `E3PressStyle`, `FixR3PlayRoamBFixtures`, `R3InPlaceKitFixture`, `R4*`). Not changed here; `D2MeFixture` is the only mp-mine one, left so the audit list is updated in one place.

## Continue 8 (hourly re-arm, sweep 19:36 UTC build 3568fe51b)

Merged `origin/ui/combined-r7` (clean). The 19:36 sweep includes Continue 6 (9ae58daa8) but not Continue 7 (5826cc728), so the ia-passport title/appearance, e4-member title and the ticket date in `sheet-*.jpg` are still the pre-fix state. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `zh-Hans-d2-me.jpg`, `en-d2-me.jpg`: the row no longer truncates, but it stacks 开始探索 and 票夹 as two full-width bars and leaves the ··· alone as a small capsule on a third line | MP `pc-actions` (wxml:96-112): 开始探索 is a text-only `pc-primary`, 票夹 has the coupon icon, same size; P22 stack rule | `App/MemberHomeHeader.swift` `actionRow` | **Fixed.** 开始探索 drops the `safari` icon (MP has none), which also gives the one-line row more room. When the row does not fit (or at accessibility sizes), 开始探索 takes the full width and [票夹][···] share the second line, so the ··· never sits alone. Labels in the stacked form may wrap to two lines instead of truncating. Needs a simulator look. |
| `*-e4-self-medals.jpg`: "Medal reads: 0" and a "Retire synthetic account" link under the public profile | No developer text on a player screen (19:50: "remove debug text from the visible fixture") | `App/ProfileSelfMedalsFixture.swift`, `DesignFixtureRegistry` | **Fixed.** New `showsTestControls` (default true for the UI tests that read the counter); the `e4-self-medals` design fixture passes false. |
| `*-ia-passport.jpg`: "Synthetic fixture: identity card goes here (MemberIdentityCardSection)" as the first card | Same | `App/DesignFixtures/IAFixtures.swift` | **Fixed.** The placeholder section is removed; the fixture hosts only the passport overview (the identity card is shown by d2-me). |
| `zh-Hans-e4-wallet-balance.jpg`: ledger reasons are English in the Chinese UI | 19:50: fixture data follows the UI language | `App/WalletCommerceFixtureHost.swift` `designLedger` | **Fixed.** Balance and points reasons go through `iaFixtureText(en, zh)` (周末城市漫步分成, 提现申请 …). The zh dates stay as the server sends them (`LocaleDisplay.civil` keeps Chinese unchanged by design, as the MP does). |
| `en-t5-order-center.jpg`: 杭州老城畅玩卡 and 已支付 in the English UI | Same | `DesignFixtureRegistry` `T5OrderCenterTransport` | **Fixed.** Title and status follow the launch language. |
| `*-e5b-badge-wall.jpg` renders dark while d2-me is light | 18:15: fixtures follow the system appearance | `App/DesignFixtures/E5bFixtures.swift` `E5bBadgeWallFixture` | **Fixed.** `.preferredColorScheme(.dark)` removed (the other e5b fixtures belong to mp-roam / a11y-dt and are left). |

Next pages in the area (no row before):

| MP page | Native view | Difference | Fixed? |
|---|---|---|---|
| `orient-score` (本局计分) | `App/OrientScoreView.swift` `OrientScoreReadyContent` | Order checked against wxml: 本局计分 · phase + total → dimensions → pending card → 结算结果 → 历史操作人工核对 (when any) → 本场榜单 → 计分时间线 → 计分申诉 → 成绩争议 → form. Native is the same order, inset-grouped `List`, text styles. | — (matches) |
| `character` (我的角色卡) | `App/CharacterCardReadbackView.swift` | MP puts 刷新角色卡 as the last section in the scroll (wxml:61); native pins it in a custom `safeAreaInset` bar with its own `bgPage` background. `CharacterSheetDetailView` already draws the in-list button when the host is `.refreshable`. | **Not done.** `CharacterCardReadbackView.swift` is byte-pinned in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md` (`test_c02 … test_sha256_manifest_covers_exclusive_sources`); the change (`.refreshable { await model.load() }` + a failure footer on the refresh section) was reverted. Needs the pin owner to re-hash. |

Still open for the owner: in English the four Me tabs (Projects / Posts / Achievements / About) do not fit a segmented control at 375 pt, so `cyAdaptiveSegmented` shows the menu picker ("Profile section · Projects"). zh fits. Options: an English label shorter than "Achievements" (en-layout call) or accept the menu.

Gates (this pass): generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, typography lint PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

### For other lanes
- mp-roam / a11y-dt: `E5bMomentFixture`, `E5bJoinFixture`, `A11yRoamAX5Fixture` still force `.preferredColorScheme(.dark)`.
- Core fixture owners: `Core/TicketWalletSyntheticFixtures.swift` ticket names ("Sample exploration ticket") are English in zh-Hans; shared with Core tests, so not changed here.

## Continue 9 (hourly re-arm, sweep 20:25 UTC build a250afd77)

Merged `origin/ui/combined-r7` (clean). The 20:25 sweep includes Continue 7 but was built before Continue 8 (77c732c08), so the ··· layout, the debug lines and the zh ledger reasons are still the pre-fix state there. Screens checked: `docs/sweeps/latest/mp-mine/zh-Hans-e4-tickets.jpg`, `zh-Hans-e4-wallet-balance.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `zh-Hans-e4-wallet-balance.jpg`: hero "128.50 CNY", rows "+58.00 CNY" / "128.50 CNY" | 20:25: amounts in zh as ¥, not "CNY"; MP profile wxml:226 shows ¥ | `App/WalletCommerceViews.swift` `WalletLedgerView` hero + `ledgerRow`; `App/WalletNumberLocalization.swift` | **Fixed.** New `WalletFormatting.symbolMoney(_:currency:)` puts the one-glyph symbol before the number (+¥58.00, ¥128.50) and keeps the sign first. The ledger hero shows ¥ in the leading symbol slot (same as `WalletEarningsHero`), rows and after-balance use it. Currencies without a one-glyph symbol and unknown currencies keep the old code suffix / unknown label. The shared `WalletFormatting.amount` is unchanged (pinned by `WalletNumberLocalizationTests`), so other wallet screens still read "… CNY"; see "For other lanes". |
| `zh-Hans-e4-tickets.jpg`: thumbnail is an empty grey box with a dot | 20:25: cover, or a `ticket` SF Symbol on `bgSurfaceSubtle` | `App/TicketWalletView.swift` `TicketWalletRow.coverIllustration` | **Fixed.** With no cover (and while / if the cover fails to load) the slot shows `ticket` in `.secondary` on `CYColor.bgSurfaceSubtle`, same size and corner radius. |
| `zh-Hans-e4-tickets.jpg`: "Sample exploration ticket" in the Chinese UI | 19:50 / 20:25: fixture data follows the UI language | `App/TicketWalletFixtureSupport.swift` | **Fixed.** The fixture reader maps the five Core synthetic names to zh (示例探索票 …) when launched in Chinese. Core JSON is unchanged, so the English UI tests that read "Sample exploration ticket" keep passing. |

### For other lanes
- ds-consistency / i18n: `WalletFormatting.amount` still renders "1,234.50 CNY" on the other wallet screens (earnings detail, withdrawal records, cart/checkout). Moving it to `symbolMoney` needs the `WalletNumberLocalizationTests` pins updated together.

Gates (this pass): generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, typography lint PASS, contract ratchet 52 failing / baseline 52 / **new 0** (the ledger detects an unknown delta by `row.changeBalance == nil`; `row.signedText(` stays out of the views per `test_wallet_number_localization`).

## Continue 10 (hourly re-arm, sweep 20:45 UTC build bb76e327c)

Merged `origin/ui/combined-r7` (clean). The 20:45 sweep includes Continue 8 but not Continue 9 (f273b1fd1), so the "CNY" ledger amounts and the grey ticket thumbnails in `sheet-*.jpg` are still the pre-fix state. Confirmed in the sheets: d2-me stacks [开始探索] over [票夹][···] (en) and fits one row (zh); the ia-passport, e4-member and badge-wall titles/appearance are fixed. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-e4-self-medals.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `en-e4-self-medals.jpg`: name line reads "— City explorer" | MP `cy/profile` wxml:69 `<text wx:if="{{growthLevel > 0}}">Lv.{{growthLevel}} 城市探索者</text>`; no placeholders as data | `App/SocialPublicProfileView.swift` identity head | **Fixed.** The Lv line shows only for a known level > 0. |
| `*-e4-self-medals.jpg`: "Looks like you're offline. Showing what's saved." banner on a normal profile | Sweep fixtures are online player screens | `App/ProfileSelfMedalsFixture.swift` | **Fixed.** The design fixture (`showsTestControls: false`) reads online; UI-test hosts keep the offline example. |
| `*-e4-self-medals.jpg`: 帖文 empty reads 暂无动态。 / "No posts yet." | MP 推文 `cy-empty` copy 还没有帖文 | `App/ProfileAuthorPostsSection.swift` | **Fixed.** Uses the existing `club.tab.feed.empty` (还没有帖文 / No posts yet), identifier unchanged. |
| same: a "Refresh posts" button row above the posts | MP refreshes by pull-down only | same | **Not done.** `profile.postsRefresh.refresh` is driven by `ProfileAuthorPostsRefreshFlowTests` (taps it twice); moving it to `.refreshable` needs that test rewritten with the pull gesture. |

Still open for the owner: the en Me tab picker falls back to the menu ("Profile section · Projects") because four segments do not fit at 375 pt.

Gates (this pass): generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 11 (half-hourly re-arm, sweep 21:09 UTC build 405948d58)

Merged `origin/ui/combined-r7` (clean). The 21:09 sweep was built before Continue 10 (e1668c680), so the self-medals "— City explorer", offline banner and 暂无动态 in `sheet-*.jpg` are the pre-fix state. No new mp-mine rows in the 21:20 coordinator sweep or the contract-cleanup table. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`.

| Screenshot | MP | Native file | Fixed now |
|---|---|---|---|
| `*-t5-order-center.jpg`: 金额 reads a bare "168.00" | `subpackageMember/components/cy/order-center-entry/index.wxml:9` `money.amount(summary.amountText)` → ¥168.00 | `App/OrderCenterEntryView.swift` | **Fixed.** Uses the shared `MemberBalanceDisplay.text` (¥168.00 zh, CN¥168.00 en per the i18n r1 currency rule). |
| same: rows read 订单 → 订单号 → 状态 → 金额 → 创建时间 | MP card: title → status → 金额 → 订单号 → 创建时间, then the 联系客服 button | same | **Fixed.** Rows in MP order; a 联系客服 row (`ParticipationSupportView`, the same support page the participation footer opens; id `orderCenter.support`) follows the card. No new strings. |
| `en-d2-me.jpg`: 账户余额 reads CN¥0.00 | — | — | Kept: the app's i18n r1 rule names the currency outside Chinese (`CN¥`). |

| `components/cy/ai-chat-records` (Settings → AI 对话记录) | option sheet 导出对话记录 / 清除对话记录 (danger); empty export toasts 还没有对话记录 | `App/NPCChatDataReadSettingsEntry.swift` | **Fixed** the empty-export toast (还没有对话记录 / No chat records yet). Kept the app-only 查看 option (data access) first. Not done: MP clear toast names the count (已清除 N 条对话 / 没有需要清除的对话); `clearNPCChatLogs` returns no count. |

Every `subpackageMember` page now has a row; next runs re-scan the components (`ai-chat-records`, `scene-member-withdraw-history`, …).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 12 (hourly re-arm, sweep still 21:09 UTC build 405948d58)

Merged `origin/ui/combined-r7` (clean). No new sweep since Continue 11, so no new visual rows; this pass re-scans the member components.

| MP page | Native view | MP says | Fixed now |
|---|---|---|---|
| `components/cy/scene-member-withdraw-history` (+ `tixianjilu` shell) | `App/WithdrawalHistoryView.swift` | Amount: L09-023 `moneyText` = −¥ with the site amount format, ¥0 for zero, never a bare "-12.00"; first load `cy-skeleton type="list" count="4"` | **Fixed.** Rows and the detail sheet use `WithdrawalAmountDisplay` (`.currency(code: "CNY")` in the UI locale: −¥12.30 zh, -CN¥12.30 en; ¥0.00 for zero; "—" when unknown). The skeleton shows four rows. `WithdrawalParityFlowTests` now checks "12.30" + "¥" instead of the bare "-12.30" (pin followed the MP format). Title, empty (还没有发起提现), login / denied / failed copy, statuses, load-more + 更多提现记录加载失败 · 重试 already matched. The day-grouped sections stay (layout, no new content). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 13 (half-hourly re-arm, sweep still 22:11 UTC build 8fa84e4d3)

Merged `origin/ui/combined-r7` (clean). No mp-mine rows in the 22:20 sweep or the contract-cleanup table; this pass continues the member components without a row.

| MP page | Native view | MP says | Fixed now |
|---|---|---|---|
| `components/cy/scene-member-order-history` | `App/ProfileOrdersView.swift`, `App/ProfileOrderFilterSection.swift` | Filter tabs on top (9 MP options in MP order) → skeleton → 订单加载失败 / 登录后查看订单 / 当前身份不能查看订单 → 还没有城市路线订单 + 去发现城市路线 → 当前筛选暂无订单 → cards (mode tag + state / name / time / place, 实付款 / 待付款 line, 取消订单 · 立即支付 / 取消并退款 · 查看详情 / 查看退款详情 / 查看处理进度, 已下架) | — (matches; the chip row is the system filter `Picker(.menu)` per G-053, same nine options in MP order) |
| `components/cy/scene-qr-coupon` | `App/CouponCodeView.swift` | Live code: `cy-qr-voucher` title = coupon name, desc 出示给商家扫码核销, then the code, 二维码 Ns 后自动刷新, 刷新二维码 | **Fixed.** The ready state shows the coupon name (when read) and 出示给商家扫码核销 / "Show this to the merchant to scan and redeem" above the code (existing key `couponCode.presentToMerchant`, id `couponCode.voucherHead`). Not-started, not-mine, used / expired / revoked results already matched. Kept: native 核销状态暂未更新 footnote for the MP poll inline error. |
| `components/cy/report-sheet` | `im.reportPeer.*` sheet (IM / profile report) | loading → reasons → form (举报原因 / 具体说明 / 被举报方看不到你的身份 / 换个原因 · 提交举报) → 举报已提交 / 提交结果未知 | — (copy and stages already ported) |
| `components/cy/scene-share-invite` + profile 关于 `探索与更多` (wxml:533-545) | `App/AccountView.swift` `aboutTabSections` | 探索与更多 = 我的优惠券 → **邀请好友** (personal code via `/api/user/player-code`) → 当前权益 | **Fixed.** The personal-code row (我的邀请码, BL-71) sat among the app-only rows below 当前权益; it now leads the 探索与更多 section as **邀请好友 / Invite friends** (`gift`, new key `account.inviteFriends`, id `account.playerCode` unchanged, destination unchanged), before the app-only 邀请记录 / 填写邀请人. Not done: the MP share card copy (一起探索城市里的新玩法, 分享链接) on the code page; `PlayerCodeAndJoinSection` belongs to the player-gap owner. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.
| `components/cy/scene-member-order-detail` | `App/ProfileOrdersView.swift` detail + `App/ProfileOrderSourceDetailSections.swift` | 订单明细 (订单号 / 票种 / 日期与时间 / 集合点) → 支付明细 → 和队友一起出发 (仅邀请可加入 switch, 叫上队友) → 订单进度 → 支付信息 → 开票 → 报名人 → 凭证与有效期 → 联系客服 · 复制订单号 → 去支付 / 查看记录 | — (spot-checked: sections, keys and order were ported in earlier rounds, FIN-16 / orderParity). Kept: the 仅邀请可加入 choice is the `team.invitationOnly` toggle on the next step (`TeamCreateView`), still chosen before the team is created, as the MP comment requires. Not done: MP note 场次已开始，只能建仅邀请队伍 (no `teamStarted` field in `ProfileOrder`). |
| `components/cy/pass-unlock` (market/pass post-purchase reveal) | `App/PassMarketViews.swift` | Animated unlock steps after a pass purchase | Not done: purchase-adjacent and gated (see `market/pass` row); no native reveal. |

## Continue 14 (hourly re-arm, sweep still 22:11 UTC build 8fa84e4d3)

Merged `origin/ui/combined-r7` (clean). Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `zh-Hans-d2-me.jpg`, `zh-Hans-e4-member.jpg`: name and city read "Synthetic member" / "Synthetic City" in the Chinese UI | 19:50: fixture data follows the UI language | `App/MemberHomeFixture.swift` `MemberHomeFixtureReader.identity()` | **Fixed.** `iaFixtureText` (示例会员 / 示例城市). The en UI tests (`MemberHomeFlowTests`) still read the English names. |
| `zh-Hans-e4-self-medals.jpg`: "Synthetic medal owner" in the Chinese UI | same | `App/ProfileSelfMedalsFixture.swift` | **Fixed** (示例勋章主人; `ProfileSelfMedalsFlowTests` runs in en). |
| `*-ia-passport.jpg`: tab root title reads 护照 / Passport while the real tab root (`AccountView`, `tabBar.mine`) and d2-me read 我的 / Me | OWNER RULE 2: one top-left title per tab root | `App/DesignFixtures/IAFixtures.swift` | **Fixed.** `.cyRootHeader(.mine)` with the tab's own title. |
| `zh-Hans-t5-order-center.jpg`, `zh-Hans-e4-wallet-balance.jpg`: dates read `2026-11-14 10:00` in zh, formatted in en | — | — | Kept: `LocaleDisplay.civil` leaves zh server dates unchanged by design (as the MP shows them). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, check_l10n no failure in my files (6 failures are in other lanes' files: `ProjectEditPlaySetupRows`, `OfficialPrivateViews`, `SquareDetailView`), contract ratchet 52 failing / baseline 52 / **new 0**.

### For other lanes
- i18n-r3: `check_l10n.py` fails on combined-r7 in `App/MPGap/AccountPublish/ProjectEditPlaySetupRows.swift`, `App/OfficialPrivateViews.swift`, `App/SquareDetailView.swift`.

### Component coverage (Continue 14)

Remaining `subpackageMember/components/cy/*` without a row were traced to their mounting pages: `team-report-sheet` (`pages/team/detail`, `subpackageRoam/nearby` → mp-activity / mp-roam), `scene-game-coupon-wallet` (`pages/play` → mp-journey), `npc-avatar` / `npc-chat` / `scene-route-content` / `scene-play-activity-detail` (journey), `scene-roam-poi-detail` (roam), `coop-invite-sheet` (coop → mp-activity), `merchant-correction-sheet` (merchant, gated), `scene-deep-link` (mp-nav). `dot-qr` is the 票夹 inline QR (`signup` row: NAT-12, not done on purpose) and `pass-object` is part of `pass-unlock` (gated). Every page in the mp-mine area now has a row; later runs re-check the sweep.

## Continue 15 (half-hourly re-arm, sweep 23:20 UTC build b3b03703a)

No merge needed (branch already contains combined-r7). Screen checked: `docs/sweeps/latest/mp-mine/en-d2-me.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `en-d2-me.jpg`: stacked Me card reads [Start exploring] full width, then [Ticket wallet] + a small "···" capsule | 23:20: the two primary buttons equal width in both rows; "···" as a card item or a trailing icon button | `App/MemberHomeHeader.swift` `actionRow`, `moreButton` | **Fixed.** The ··· `Menu` moved to the trailing end of the identity row (name / level / city), as a `.bordered` circle icon button (`.large`, 44 pt). The action row is now only [开始探索][票夹]: side by side when they fit, else both full width stacked. MP content unchanged (same three controls, same menu items); only the ··· placement is native chrome. Needs a simulator look. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 16 (hourly re-arm, sweep 23:37 UTC build 793c3190b)

Merged `origin/ui/combined-r7` (clean). Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`. That build predates continue 15, so the Me card button row is not re-checked here.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `en-d2-me.jpg`: the Me tabs are a "Profile section · Projects ⌃" menu in English. zh-Hans shows the segmented 项目 / 帖文 / 成就 / 关于. | MP tabs 项目 / 推文 / 成就 / 关于 are a tab row on every language. OWNER RULE 2: one pattern. | `App/AccountView.swift` `AccountMineTab`, `App/SocialPublicProfileView.swift` `profileTabs` | **Fixed.** `cyAdaptiveSegmented` falls back to the menu when one segment does not fit. A quarter of 343 pt is too narrow for "Achievements". The tab now uses its own key, `account.mine.tab.achievements` (en **Awards**, zh-Hans 成就, unchanged), on 我的 and on the public profile, so both tab rows read the same. The 成就 section header keeps `social.achievements`. UI tests that tap the public profile tab now tap "Awards". Needs a simulator look at 375 pt en. |
| `en-e4-member.jpg` / `en-ia-passport.jpg` | — | `MemberHomeFixture`, `IAFixtures` | Not done. These are standalone component fixtures (member card + benefits; passport overview with capsules), not the 我的 tab root. The real root is `d2-me`. Left as they are for the a11y-dt lane, which uses the passport fixture. |
| `en-*`: amounts read `CN¥0.00` / `CN¥168.00` | 20:25: zh shows ¥ | — | Kept. That is the en-US system currency format for CNY. zh shows ¥ (`zh-Hans-*`). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, missing string keys 0, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 17 (half-hourly re-arm, sweep 00:10 UTC build 283dd3b52)

Branch already contains combined-r7. That build has continue 15 (··· on the identity row) but not continue 16 (en **Awards** tab), so the en tab row still shows the menu fallback there. No mp-mine rows in the 23:50 / 00:20 coordinator sweeps. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `en-d2-me.jpg`, `zh-Hans-d2-me.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `en-d2-me.jpg`, `zh-Hans-d2-me.jpg`: Me card [开始探索][票夹] now equal width ✓ and ··· on the identity row ✓; but 票夹 / Ticket wallet has no glyph and its text sits right of centre (an empty icon gap) | MP `pc-ticket`: coupon icon + 票夹, same size and colour as the primary | `App/MemberHomeHeader.swift` `ticketsButton` | **Fixed.** The label is an explicit `HStack { Image("ticket"), Text }` centred in the full-width frame instead of a system `Label`. Same key, id and action. Needs a simulator look. |
| `*-e4-settings.jpg`: the account card reads "Mia Chen · Lv.7" in both languages, beside 示例会员 / Synthetic member Lv.3 on d2-me | 19:50: fixture data follows the UI language | `App/DesignFixtures/DesignFixtureRegistry.swift` `E4SettingsFixture` | **Fixed.** Same member as d2-me: `iaFixtureText("Synthetic member", "示例会员")`, Lv.3. No test reads the old name. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 18 (hourly re-arm, sweep 00:37 UTC build f8574edab)

Merged `origin/ui/combined-r7` (clean, 78 commits). That build has continue 16 (en **Awards**: the four tabs are now segmented in en ✓) but not continue 17. No new mp-mine rows in the 00:50 coordinator sweep. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `*-d2-me.jpg` 项目 tab: only 我的资产 · 账户余额 | MP `cy/profile` wxml:182-245 for a self player: 我的订单 (only with orders) → **我的项目 header + 管理全部 (always)** → 视频悬赏 (hidden at 0) → 我的资产 → **通行证与礼品 (always for players)** | `App/DesignFixtures/D2Fixtures.swift` `D2MeFixture` | **Fixed (fixture).** The real `AccountView` (Passport host) already draws `ProfileSelfProjectsEntry` and `MPPassAssetsLink`; the fixture hand-drew only the balance. It now shows 我的项目 with the 查看全部项目 link, then 我的资产 with 账户余额 and 通行证与礼品, in MP order. |
| same, real screen | MP shows no preview, no empty text and no refresh button when there are no projects (block gated on `projectPreviewList.length \|\| projectErr`) | `App/ProfileSelfProjectsSection.swift` | **Not done.** The section draws `profile.selfProjects.empty` and a 刷新 button; both are driven by `ProfileSelfProjectsFlowTests` (taps refresh, waits for the empty text) and `test_profile_self_projects.py`. Moving refresh to pull-down needs those tests rewritten (same case as the posts refresh row, continue 10). |
| `zh-Hans-e4-wallet-balance.jpg`: dates `2026-11-06 18:20:00` | — | — | Kept: `LocaleDisplay.civil` leaves zh server dates as given (owner-approved, see continue 14). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 19 (half-hourly re-arm, sweep 01:10 UTC build 907570051)

Merged `origin/ui/combined-r7` (clean, 48 commits). The 01:20 coordinator sweep lists mp-mine as fixed (Me card: two equal buttons, ··· top-trailing). That build predates continue 18, so the d2-me 项目 tab still shows only 我的资产 there. Every `pages/member/*` and `subpackageMember/*` page now has a receipt row. The four without one (`cy-frames`, `cy-illus`, `cy/timeline`, `roleBadge`) are shared drawing primitives, not pages. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`.

| Screenshot | MP / brief | Native file | Fixed now |
|---|---|---|---|
| `*-e4-member.jpg`: a second 我的 / Me root that shows the card with one full-width 票夹 (no glyph), no [开始探索], no tabs, and 当前权益 right under the card. This is the layout the 14:13 check removed. | MP `cy/profile`: card → [开始探索][票夹] → tabs 项目/推文/成就/关于; 当前权益 is in 关于 (wxml ~533) | `App/DesignFixtures/DesignFixtureRegistry.swift`, `App/DesignFixtures/D2Fixtures.swift` | **Fixed (fixture).** `e4-member` now mounts `D2MeFixture(initialTab: .about)`, the same MP structure as d2-me, opened on 关于 so 当前权益 is still the shot's subject. `MemberHomeFixtureHost` is unchanged for `MemberHomeFlowTests` (`--uitesting-member-parity`). |
| same: the single 票夹 button has no glyph | MP `pc-ticket`: icon + 票夹 | `App/MemberHomeHeader.swift` (single-button branch, used when 开始探索 has no destination) | **Fixed.** That branch now calls the shared `ticketsButton(…, fixedLabel: false)`: same glyph, centring, key, id and a11y control as the paired button. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 20 (hourly re-arm, sweep 01:40 UTC build a32387e9b)

Merged `origin/ui/combined-r7` (clean). That build predates continue 19 (e4-member still shows the old card), so it is not re-checked here. No mp-mine rows in the 01:20 / 01:50 coordinator sweeps, so this run starts the "next round" list (P23–P31, motion, states). Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`.

| Page / screenshot | Principle → MP | Native file | Fixed now |
|---|---|---|---|
| `*-e5b-badge-wall.jpg`: earned and locked badges mixed in one grid; header reads "3/6 · 已收集 3/6" (count twice) | P24 inside the MP badge-wall order: 已点亮 group, then 未解锁; locked = the badge's own shape desaturated **and dimmed** | `App/DesignFixtures/E5bFixtures.swift` `E5bBadgeWallFixture`, `App/ObjectBadgeViews.swift` `ObjectBadgeWallBadgeLabel` | **Fixed.** The fixture now draws the real wall's structure (`ObjectBadgeWallView`): ring + `CYCollectedLockedSummary` (已收集 3 · 未解锁 3), then 已点亮 / Unlocked and 未解锁 / Locked groups with the existing keys. Locked tile art keeps `.grayscale` and adds `.opacity(0.55)`; name and condition text keep full contrast. AX5 one-column layout unchanged. Before/after fixture: `e5b-badge-wall`, `a11y-badges-ax5`. |
| `*-e4-wallet-balance.jpg` (余额流水) | P23: balance on top, segmented 全部/收入/支出, month groups, source · time · signed amount (+ green, − primary) | `App/WalletCommerceViews.swift` | — Already meets P23; no change. zh dates stay as the server sends them (continue 14). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 53 failing / baseline 52 / new 1. The one new failure is `test_category_roam_registration…test_category_adapter_missing_duplicated_moved_or_assertion_drift_rejected`. It does not read any file this run touched (it bit-flips the category gate file), and run alone it passes (5 tests OK in 240 s), so this is a time-out under load, not a regression. `test_object_badge_wall_layout.py` pins (`.grayscale(badge.isLocked ? 1 : 0)`, no `.lineLimit(`) are kept.

## Continue 21 (half-hourly re-arm, sweep 02:10 UTC build 41374363f)

Merged `origin/ui/combined-r7` (clean, 57 files). That build predates continue 20, so the badge wall groups are not re-checked here. No mp-mine rows in the 02:05 / 02:20 coordinator notes. Every remaining Not done row is blocked: the byte pin on `CharacterCardReadbackView`, and the posts / projects refresh rows that UI tests drive. So this run works "Next round" item 2 (motion and feedback). Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`. The public profile (`e4-self-medals`) shows 帖文 / 成就 / 关于, with no 项目 tab. That matches the MP, because 项目 is self-only (wxml:154 `isSelf && activeTab === 'projects'`).

| Page | Principle → MP | Native file | Fixed now |
|---|---|---|---|
| 我的 tabs 项目 / 帖文 / 成就 / 关于 (`d2-me`) and public profile tabs (`e4-self-medals`) | Next round 2: a selection change gets `.sensoryFeedback(.selection)`. MP `cy-tabs` bind:change. | `App/AccountView.swift`, `App/SocialPublicProfileView.swift`, `App/DesignFixtures/D2Fixtures.swift` | **Fixed.** `.sensoryFeedback(.selection, trigger:)` on each segmented tab picker. The haptic is system-provided, so it needs no Reduce Motion fallback. Order, keys and ids are unchanged. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 22 (hourly re-arm, sweep 02:10 UTC build 41374363f)

Merged `origin/ui/combined-r7` (clean, 67 files). The sweep build is the same as in continue 21, and the 02:05 / 02:20 coordinator notes have no mp-mine rows. The blocked Not done rows are unchanged, so this run continues "Next round" item 2 (motion and feedback) on the 积分明细 / wallet ledgers.

| Page | Principle → MP | Native file | Fixed now |
|---|---|---|---|
| `subpackageMember/points-history` 全部 / 获得 / 使用 chips (`e4-wallet-points`), 余额流水 全部 / 收入 / 支出 (`e4-wallet-balance`) | Next round 2: a filter change gets `.sensoryFeedback(.selection)`. MP `cy-tabs variant="chip"` bind:change="onFilter". P23 already met: balance on top, month groups, reason · time, signed delta + after-balance trailing. | `App/WalletCommerceViews.swift` `WalletLedgerView` | **Fixed.** `.sensoryFeedback(.selection, trigger: direction)` on the direction picker. |
| `subpackageMember/income-detail` 收益 / 分佣 tabs and 全部 / 创作 / 品牌 filter (`e4-wallet-income`) | same | `App/WalletCommerceViews.swift` (revenue tabs, `WalletIncomeSegment` filter) | **Fixed.** `.sensoryFeedback(.selection, trigger:)` on both pickers. Keys, ids and order are unchanged. The haptic is system-provided, so it needs no Reduce Motion fallback. |
| `subpackageMember/market/pass` tabs and the pass detail 自己用 / 送朋友 switch | same; MP `cy-tabs` bind:change | `App/PassMarketViews.swift` | **Fixed.** `.sensoryFeedback(.selection, trigger: tab)` and `trigger: state.forGift`. Keys and ids are unchanged. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 23 (half-hourly re-arm, sweep 03:04 UTC build ad55acd94)

Merged `origin/ui/combined-r7` (already up to date). No mp-mine rows in the 03:15 coordinator note. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`. Every earlier fix shows there (equal [开始探索][票夹] with glyph, four tabs, 我的项目 / 我的资产, badge groups, ¥ amounts in zh), and there are no new visual issues. The blocked Not done rows are unchanged, so this run works "Next round" item 3 (all states, with a design fixture for each).

| Page | MP states (`subpackageMember/signup/index.wxml`) | Native file | Fixed now |
|---|---|---|---|
| 票夹 / Ticket wallet (`e4-tickets`) | empty 还没有票 + 去探索 (wxml:51); error 票夹没能打开 + 重试 (wxml:44); no-permission 登录后查看票夹 + 登录 (wxml:48); loading 正在加载我的票 (wxml:40) | `App/TicketWalletFixtureSupport.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed (fixtures).** `TicketWalletView` already draws all four states. Only `e4-tickets` (content) was a design fixture, so the sweep never showed them. New ids `e4-tickets-empty`, `e4-tickets-error` and `e4-tickets-guest` mount the real view on the existing synthetic reader scenarios. They wire `onExplore` / `onSignIn` so the one MP action renders. With no argument, `TicketWalletFixtureHostView()` keeps the UI-test launch argument path unchanged. Coordinator: please add these ids to the mp-mine sweep. |
| 余额流水 / Balance ledger (`e4-wallet-balance`) | App ledger (MP has no standalone page; balance sits under 我的资产, profile wxml:226). States: empty, error + 重试 | `App/WalletCommerceFixtureHost.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift`, `App/WalletCommerceViews.swift` `WalletLedgerView` | **Fixed.** New fixtures `e4-wallet-balance-empty` (`--wallet-ledger-empty`) and `e4-wallet-balance-error` (the first read fails with `--wallet-ledger-recover`, and 重试 recovers). They are passed through a new `stateArguments` on the host, and the launch line is unchanged. The balance empty state was a bare text row; it now uses the same `ContentUnavailableView` (tray) as the income and points ledgers, with the same key and id. `.assetPoints` keeps its text row (`WalletCommerceFlowTests` reads it as static text). No points-empty fixture: `.points` reads `api/user/points/list`, which the empty flag does not cover. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 24 (hourly re-arm, sweep 03:49 UTC build 733bfb368)

Merged `origin/ui/combined-r7` (46 commits, clean). The 04:00 coordinator note has no new mp-mine findings. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`. The badge wall groups, the ¥ amounts and the equal Me buttons all show there, and there are no new visual issues. The blocked Not done rows are unchanged (the `CharacterCardReadbackView` byte pin, plus the posts / projects refresh rows that UI tests drive). So this run continues "Next round" item 3 (all states, with a design fixture for each).

| Page | MP states | Native file | Fixed now |
|---|---|---|---|
| 积分明细 / Points history (`e4-wallet-points`) | `subpackageMember/points-history/index.wxml:10-11`: error 积分明细加载失败 + 重试; empty 还没有积分记录 | `App/WalletCommerceFixtureHost.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed (fixtures).** `WalletLedgerView(.points)` already draws both states (`ContentUnavailableView` tray / `WalletIssueView` with one bordered 重试). The paged read `api/user/points/list` was not covered by the `--wallet-ledger-*` flags, so the sweep could not show the states. A new pair of flags, `--wallet-paged-ledger-empty` and `--wallet-paged-ledger-recover`, applies only to the paged `api/user/points/list` and `api/user/balance/list`. The `--wallet-ledger-*` flags that `WalletCommerceFlowTests` uses are unchanged. New ids are `e4-wallet-points-empty` and `e4-wallet-points-error`; in the error fixture, 重试 recovers to the rows. |
| 收益明细 / Income detail (`e4-wallet-income`) | `subpackageMember/income-detail`: empty per filter (`WalletPointsLedgerEmptyState`, R11-PC-D-2) | same | **Fixed (fixture).** New id `e4-wallet-income-empty` uses the same paged empty flag. |

Coordinator: please add `e4-wallet-points-empty`, `e4-wallet-points-error`, `e4-wallet-income-empty` (and the continue 23 ids `e4-tickets-empty`, `e4-tickets-error`, `e4-tickets-guest`, `e4-wallet-balance-empty`, `e4-wallet-balance-error`) to the mp-mine sweep.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 25 (half-hourly re-arm, sweep 03:49 UTC build 733bfb368)

Merged `origin/ui/combined-r7` (30 commits, clean). The sweep build is the same as in continue 24, and the 04:20 / 04:30 coordinator notes have no mp-mine rows (the sign-in requirement is mp-nav's). The blocked Not done rows are unchanged, so this run continues "Next round" item 3 (all states, with a design fixture for each) on the 我的 tab content sections.

| Page | MP states (`subpackageMember/components/cy/profile/index.wxml`) | Native file | Fixed now |
|---|---|---|---|
| 我的项目 / My projects (`e4-self-projects`) | error 项目加载失败 + 重试 (wxml:192-195) | `App/ProfileSelfProjectsFixture.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed (fixtures).** The design fixture showed the UI-test controls ("Projects reads: N", "Retire synthetic account") and the offline banner, and its owner name and project titles were English in zh. The host now has `showsTestControls` (default true, so the UI tests are unchanged). The sweep ids pass false, which hides the controls and the offline banner. Names and titles use `iaFixtureText`, and en keeps the strings the UI tests read. New id `e4-self-projects-error` uses the `failure` scenario: the first read fails and 重试 recovers. No empty fixture, because the MP hides the block when there are no projects (the continue 18 Not done row). |
| 成就 · 成长记录 / Growth (`e4-self-growth`) | error 成长记录加载失败 + 重试 (wxml:364) | `App/ProfileSelfGrowthFixture.swift`, `App/ProfileSelfGrowthSection.swift`, `Resources/Localizable.xcstrings`, registry | **Fixed.** The fixture got the same `showsTestControls` / `iaFixtureText` treatment. New ids are `e4-self-growth-zero` (a new player with all zeros) and `e4-self-growth-error` (the first read fails; 重试 recovers). The section's whole-read failure used the shared growth-center title. It now uses the MP title through `failedTitle:` with the new key `profile.selfGrowth.failed` (成长记录加载失败 / Couldn't load your growth record). The partial center / progress issues keep the shared copy. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Coordinator: please add `e4-self-projects`, `e4-self-projects-error`, `e4-self-growth`, `e4-self-growth-zero` and `e4-self-growth-error` to the mp-mine sweep, together with the continue 23 / 24 ids.

## Continue 26 (hourly re-arm, sweep 04:46 UTC build 13a6690eb)

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts and `tools/check_design_consistency.py` taken from combined-r7; `DesignFixtureRegistry.swift` kept both sides' cases; xcstrings = combined-r7 plus `profile.selfGrowth.failed`; pbxproj regenerated). The 04:30 / 04:45 / 04:50 coordinator notes have no mp-mine rows. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg`: no new visual issues. zh dates on 余额流水 / 订单查询 stay the server text (`LocaleDisplay.civil` returns the MP `createTimeText` as-is in zh by design; shared Core helper, not changed). The blocked Not done rows are unchanged, so this run continues "Next round" item 3 (all states, with a design fixture for each).

| Page | MP states (`subpackageMember/components/cy/scene-member-withdraw-history/index.wxml`) | Native file | Fixed now |
|---|---|---|---|
| 提现记录 / Withdrawal history (`e4-wallet-withdrawals`; MP `subpackageMember/tixianjilu`) | skeleton while loading; empty 还没有发起提现 (wxml:20); error 提现记录加载失败 + 重试, denied 当前身份不能查看提现记录 (wxml:18) | `App/WalletCommerceViews.swift` `WalletWithdrawalsView`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed.** The whole-read failure showed the shared wallet title; it now passes the MP titles through `failedKey: "withdrawal.history.failed.title"` and `deniedKey: "withdrawal.history.denied.title"` (existing keys, en + zh). The signed-out title stays the shared one, because `WalletCommerceFlowTests.testWithdrawal401ShowsSignInWithoutRetry` reads it. New fixture ids `e4-wallet-withdrawals-empty` (`--wallet-withdrawals-empty`) and `e4-wallet-withdrawals-error` (`--wallet-withdrawals-recover`: the first read fails, 重试 recovers). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Coordinator: please add `e4-wallet-withdrawals-empty` and `e4-wallet-withdrawals-error` to the mp-mine sweep.

## Continue 27 (half-hourly re-arm, sweep 05:15 UTC build a4142df0d)

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts, `tools/check_design_consistency.py`, xcstrings and pbxproj taken from combined-r7, which already holds every mp-mine key; `DesignFixtureRegistry.swift` kept both sides' cases; pbxproj regenerated). Coordinator sweep 11-28 ~05:35 has two mp-mine P2 rows; both are fixed here. Screens checked: `docs/sweeps/latest/mp-mine/en-ia-passport.jpg`, `en-e4-self-medals.jpg`.

| Finding | MP | Native file | Fixed now |
|---|---|---|---|
| Badge totals disagree: Me stats card "Badges 3 of 12" vs badge wall ring "3 / 6" (`ia-passport` vs `e5b-badge-wall`) | 勋章墙 counts lit + locked from one list | `App/PassportView.swift`, `App/DesignFixtures/DesignFixtureRegistry.swift` | **Fixed.** The card's collected count and its total now come from the same badge-wall list (`ObjectBadgeWallSummary.unlocked` / `.total`, new `badgeCollected` on `PassportOverviewContent`; the earned-rail count is only the fallback when the wall read fails). The `ia-passport` fixture total is 6, matching the badge wall fixture (3 lit, 3 locked) and `a11y-passport-ax5`. Stamps keep the album count (3 of 12 is the stamp album, a different list). |
| Public profile → Posts with no posts: blue "Refresh posts" row above a plain "No posts yet" line (`e4-self-medals`) | MP 推文 refreshes by pull-down only; empty `cy-empty` 还没有帖文 | `App/ProfileAuthorPostsSection.swift`, `App/SocialPublicProfileView.swift`, `App/AccountView.swift`, `App/ProfileAuthorPostsRefreshFixture.swift` | **Fixed** (closes the continue 10 Not done row). The refresh row is gone. The public profile refreshes the retained feed from `.cyRefreshable` on the 帖文 tab; the 我的 tab bumps `refreshTrigger` from its existing pull (`memberRefreshToken`); the UI-test host has `.refreshable`. Empty is a `ContentUnavailableView` (还没有帖文 / No posts yet, `text.bubble`), id `profile.postsRefresh.empty` unchanged. `ProfileAuthorPostsRefreshFlowTests` now pull the list instead of tapping the row; `test_profile_author_posts_refresh.py` asserts the pull contract. No "Share your first walk" action: the MP empty has no action, and the own-profile composer already sits above the section on the 帖文 tab. |

| 我的项目: a 刷新 row under the preview (continue 18 Not done row; same pattern) | MP refreshes by pull-down only | `App/ProfileSelfProjectsSection.swift`, `App/SocialPublicProfileView.swift`, `App/AccountView.swift` | **Fixed.** The 刷新 row is gone. `ProfileSelfProjectsEntry` / `ProfileSelfProjectsSection` take `refreshTrigger`; the 我的 tab passes `memberRefreshToken` and the public profile's pull (`refreshPage()`) bumps `pullRefreshToken`, so the preview reloads from the page's pull on both hosts. `ProfileSelfProjectsFlowTests.testRefreshFailure…` pulls the list instead of tapping the row. |

Not done: the 我的项目 empty `ContentUnavailableView` stays (the MP hides the block when empty; `ProfileSelfProjectsFlowTests.testTruncationAndEmpty…` reads the empty text, so removing it needs that test rewritten); `CharacterCardReadbackView` byte pin unchanged.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 28 (11-28, hourly run)

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts and xcstrings taken from combined-r7, which has no branch-only mp-mine key missing; `DesignFixtureRegistry.swift` kept both sides' cases; pbxproj regenerated). Coordinator notes up to 05:50 have no new mp-mine rows; both 05:35 rows were closed in continue 27. Sweep build is still 7a7d2708a (before continue 27), so `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg` / `sheet-en.jpg` still show the old posts refresh row and badge card count; nothing else new. Settings 成为商家 shows in the DEBUG sweep only (`PlayerLaunch.merchantCenterEnabled`, hidden in Release), so it stays as is.

| MP page | Native file | Difference | Fixed now |
|---|---|---|---|
| `subpackageMember/components/cy/profile` 项目 tab, 我的项目 (wxml:180-212) | `App/ProfileSelfProjectsSection.swift`, `Tests/AppUITests/ProfileSelfProjectsFlowTests.swift` | MP draws the preview only when `projectPreviewList.length \|\| projectErr`; no projects = header + 管理全部 link only. Native drew a `ContentUnavailableView` 还没有项目 under the header (continue 27 Not done row) | **Fixed.** The empty view is gone; the 查看全部项目 link stays, loading / error + 重试 / truncated unchanged. `testTruncationAndEmptyHaveDifferentTruthfulStates` now asserts the empty scenario shows the all-projects link, no empty text and no issue. |
| same, header link (wxml:186 `管理全部`, aria 管理全部项目) | `Resources/Localizable.xcstrings` `profile.selfProjects.all` | Native link read 查看全部项目 / View all projects | **Fixed.** 管理全部项目 / Manage all projects (MP copy; the row opens the projects manager with the 模板 tab). Same id and destination. |

Not done: `CharacterCardReadbackView` byte pin unchanged (needs the pin owner).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**, `test_profile_self_projects.py` 30 OK.

## Continue 29 (11-28, hourly run): function audit P1 / P2 rows

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts and pbxproj taken from combined-r7 and regenerated; `DesignFixtureRegistry.swift` kept both sides' cases; xcstrings kept both sides' keys, no duplicates). Per the OWNER 06:25 note, P0-5 / P0-6 stay with `fix/1128-wechat-login` / `fix/1128-apple-delete`; this run takes the mp-mine P1 / P2 rows of `origin/audit/1128-functions:docs/audits/1128-functions.md`. Level C (Settings / account rows) for all three.

| Audit item | MP | Native file:line | Fixed now |
|---|---|---|---|
| **P1-14** merchant page leaks in Release: the Settings account card of a merchant-role account opens `MerchantOperationsDocumentView(.decor)` | merchant is not in the first release | `App/ProfileSettingsProfileRoute.swift:31,40,149` | **Fixed.** The merchant `ProfileSettingsProfileAccess` init, `current(_:)` and the `.brand` destination all check `PlayerLaunch.merchantCenterEnabled` (false in Release, true in DEBUG/TEST so the existing unit tests keep their merchant cases). In Release the merchant account card is a plain, non-tappable card. Test: `Tests/ContractChecks/test_mine_p1_14_merchant_settings_gate.py`. |
| **P1-15** 填写邀请人 is a dead control (`enabled: false`, `bindingEnabled: false`) | `pages/index/index.js:454` POST `/api/user/setInviter` `{inviter_id}`, success on `code == 200` | `App/AppSessionDoorEntry.swift:27`, `App/NativeEntryLandingView.swift:15` | **Fixed.** The session's `DoorReferralService` is built with `bindingEnabled: true` (scan stays off), and the sheet is `enabled: true`. The flow is unchanged otherwise: one-time confirm dialog → `queue.manualBind` → multipart `inviter_id` → server `code == 200` before dismiss; rejected → `door.inviter.remoteFailure`. Route is `liveInProduction` in `ChinaReviewedRouteCapability`. When the deployment has no API config the page is a `ContentUnavailableView` instead of a bare text line. Pin updated with reason in `test_account_marketing_entry_integration.py`; new `test_mine_p1_15_inviter_binding.py`; request shape already in `DoorReferralTests` (`/api/user/setInviter`, `inviter_id`). |
| **P1-16** every SMS error is one generic message; backend sends code 500 + `errorCode` | — (backend `SmsVerificationService`) | `Core/AuthChannelService.swift:6-20,71,93,116`, `Core/AuthChannelCoordinator.swift:15-27,172` | **Fixed.** `StatusEnvelope` decodes `errorCode`; `AuthChannelError.sms(errorCode:)` maps SMS_RATE_LIMITED → `.rateLimited`, SMS_DAILY_LIMIT → `.smsDailyLimit`, SMS_INTL_NOT_CONFIGURED → `.smsRegionUnavailable` for both SMS sends (login + bound deregistration). New issues/keys `auth.channels.smsDailyLimit` (今日验证码发送次数已达上限，请明天再试。) and `auth.channels.smsRegionUnavailable` (暂不支持向该地区号码发送验证码…), en + zh. Unknown codes keep `businessCode`. Test: `AuthChannelServiceTests.testBackendSMSErrorCodesMapToTypedFailures`. The Alipay-login half is dropped (owner 04:45: no Alipay login). |
| **P2-5a** 私人主页 row always opens "disabled" (`ReviewedAppDeployment.privateHome` never set) | MP has no 私人主页 | `App/AccountView.swift:352` | **Fixed.** The section renders only when `privateHomeCoordinator != nil` (no dead control, OWNER RULE 2). The fixture host and UI test still mount the link with a coordinator. |
| P2-5b Apple full name dropped → every new Apple user is 城瘾用户 | — | `Core/AuthChannelService.swift` `loginWithApple` | **Not done.** Sign-in-with-Apple code is being changed by `fix/1128-apple-delete`; the backend field for the name is not confirmed. Next run: after the first Apple sign-in, send the credential `fullName` as the nickname through the existing profile update when the server nickname is the default. |
| P2-5c participants reject +1, legal zh-only for US, no bind-phone | — | backend regex / legal | Not done: backend (participant regex) and legal copy owner. |

Not done: `CharacterCardReadbackView` byte pin unchanged (needs the pin owner).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 30 (11-28, half-hourly run): ADA audit rows for mp-mine

Branch was up to date with `origin/ui/combined-r7`. The twin run's continue 29 already closed P1-14 / P1-15 / P1-16 / P2-5a; this run's duplicate commits were dropped. P2-5b (Apple full name) stays Not done: Sign-in-with-Apple code belongs to `fix/1128-apple-delete` right now. This run takes the mp-mine rows of `origin/audit/1128-ada:docs/audits/1128-ada.md`.

| ADA row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| e4-member (关于 → 当前权益): a player sees merchant capabilities (Publish coupons, In-store redemption) as locked rows | `subpackageMember/components/cy/profile/index.js:65-78` `buildBenefits`: 发布路线 · 到店核销 · 分支/条件玩法 · 博弈机制 · 开放门店为城市节点 · 勋章设计 · 建群 · 我的收益 (no 发布优惠券) | `Core/MemberHome.swift` `MemberBenefit`, `App/MemberHomeHeader.swift` `MemberBenefitsSection` | C | **Fixed.** The app-only 发布优惠券 row is gone (MP order is now exact; key `member.benefit.publishCoupons` removed). New `MemberBenefit.isMerchantCapability` (到店核销, 开放门店为城市节点): a player in Release does not see these rows while locked (`PlayerLaunch.merchantCenterEnabled` false); DEBUG / TEST keep the MP list, so the sweep still shows them. `MemberHomeTests` updated (the role-info case now unlocks only 发布路线). |
| e4-wallet-balance: the hero label "余额流水 / Balance ledger" repeats the nav title; EN reasons wrap because the amount column is wide | MP 我的资产 label 账户余额 (`cy/profile/index.wxml:230`) | `App/WalletCommerceViews.swift` `balanceHero`, `ledgerRow` | C | **Fixed.** Hero label is the new key `wallet.balanceHero` (账户余额 / Account balance); the title stays 余额流水. The amount column is `.fixedSize(horizontal:)` in the row layout (not at AX sizes, where the row already stacks), so the reason takes the rest of the width. Not changed: zh dates stay the server text through `LocaleDisplay.civil` (shared Core helper, decided in continue 26). |
| ADA fixture hygiene: `d2-me` / `e4-member` / `e4-settings` read "Synthetic member · Synthetic City" (EN) and 示例会员 · 示例城市 (zh); the city disagrees with the Hangzhou passes | — (fixture) | `App/MemberHomeFixture.swift:55`, `App/DesignFixtures/DesignFixtureRegistry.swift:355`, `Tests/AppUITests/MemberHomeFlowTests.swift` | B | **Fixed.** Member is Lin Yu / 林雨 in Hangzhou / 杭州 (real-length EN name, same city as the pass fixtures); the settings card uses the same name. `MemberHomeFlowTests` read the new strings. Core tests keep their own synthetic data. Not done: ticket fixture names ("Sample … ticket") are read by `TicketWalletFlowTests` / `RoamEnrolledChaptersFlowTests`; the ticket page itself (ADA e4-tickets: Upcoming/Past, pass card) is the next row. |
| ADA e4-tickets: add an Upcoming / Past `Picker`, a pass card, `ContentUnavailableView` | MP `signup/index.wxml:16-18` (F13) has one list of usable tickets and no status filter; empty = 还没有票 + 去探索 | `App/TicketWalletView.swift:75,128` | B | **Kept as MP (OWNER RULE: MP decides sections).** No Upcoming / Past split (that would add a section the MP does not have; unpaid / past live in 我的订单). Empty state already has the one 去探索 action. Not done: the pass-card look (cover art, perforation) for the row itself, and Add to Apple Wallet (no pkpass from the backend). |

Not done: P2-5b (Apple full name, waits on `fix/1128-apple-delete`), the ticket pass-card look, `CharacterCardReadbackView` byte pin.

Gates (each push): generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

## Continue 31 (11-28, hourly run): ADA audit rows for mp-mine (continued)

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts taken from combined-r7; `DesignFixtureRegistry.swift` kept both sides' cases; xcstrings = combined-r7 plus the branch-only keys, as JSON, no duplicates; pbxproj regenerated). The 06:25 – 07:05 coordinator notes have no new mp-mine rows. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg` (build ffeef67c7, before continue 30, so 发布优惠券 still shows there). P2-5b (Apple full name) is covered by `fix/1128-apple-delete` commit `1b9caf4ee` ("send Apple givenName/familyName on first Apple sign-in"); not duplicated here, waiting for the coordinator merge.

| ADA row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| ia-passport (P0): badge glyphs change with the UI language (EN flag/sun, ZH lightning) and the art differs from the badge wall; names "First Roam" vs the wall's "First Stamp" | `subpackageMember` badge wall (`ObjectBadgeWallView`, server `badge.image`, MP `badge-demo.png` fallback) | `App/PassportView.swift` `PassportBadge`, `badgeObject`; `App/DesignFixtures/DesignFixtureRegistry.swift`, `E5bFixtures.swift` | B | **Fixed.** `PassportBadge` carries the server `iconUrl`; the passport rail draws `ObjectBadgeTileArtwork` (the wall's artwork, MP medal fallback) instead of `ClubBadgeArt`, whose emblem was picked from the localized name. One badge object on both screens, no locale-dependent glyph. Fixture names now match the wall (夜猫子 / 第一枚印章 / 菜场常客, total 6). |
| d2-me (P1, P22): both [开始探索][票夹] filled | MP `pc-actions` same size; look per OWNER RULE 2 / P22 (primary filled + secondary bordered) | `App/MemberHomeHeader.swift` `actionRow`, `ticketsButton`, new `MemberCardActionStyle` | B | **Fixed.** In the pair, 开始探索 stays `.borderedProminent` and 票夹 is `.bordered`, both `.large` and equal width in the row and in the stacked fallback. A lone 票夹 (member header without 开始探索) stays the one prominent action. |
| e4-settings (P1): every row is its own card, so the page is long and unlike iOS Settings | MP `pages/shezhi/shezhi.wxml:9-36`: one continuous `sz-menu` list, 退出账号 below it | `App/SettingsView.swift` `body` Form | C | **Partly fixed.** The Form uses the system `.listSectionSpacing(.compact)` (allowed by the `section spacing` gate), so the one-row groups sit tight and read as one list, as the MP does. MP row order unchanged. Not done: merging rows into shared sections — each entry (`SettingsIdentityApplicationEntries`, `ProfileSettingsFavoritesEntry`, `SettingsPrivacyLocationEntry`, `NPCChatDataReadSettingsEntry`, …) owns its own `Section` with sheets / dialogs attached; regrouping needs a row-only API per entry and a simulator check. The "AI chat records" row has no chevron on purpose: it is a Button that opens the MP option sheet, not a push. |
| e5b-badge-wall (P1): two earned badges show 已点亮 / "Unlocked" instead of a date; no Share | MP `subpackageP3/pages/badge-wall/index/index.wxml:56` meta = `item.locked ? (cond \|\| 尚未点亮) : (time \|\| 已点亮)`; the list view has no share | `App/DesignFixtures/E5bFixtures.swift` | B | **Fixed (fixture).** The wall already follows the MP rule (date when the server sends one, 已点亮 otherwise); the fixture now gives every earned badge an `unlockTime`, so the sweep shows dates. No Share added (the MP list has none; OWNER RULE). Per-badge art comes from the server `iconUrl`; the fixture has none, so the MP medal fallback shows. |
| t5-order-center (P1): a pre-filled order number field and a 查询 row above the result (form-like) | MP `subpackageMember/components/cy/order-center-entry/index.wxml:1-14`: opened with an order id; cy-empty for non-ready states, else one card (title → status → 金额 → 订单号 → 创建时间) and 联系客服. No lookup field | `App/OrderCenterEntryView.swift` `body` | C | **Fixed.** When the page is opened with an order number (deep link, fixture) the lookup section is not drawn, so it reads like the MP: summary card + 联系客服. The field stays only for the app-only manual lookup (no number given). States and retry unchanged. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Next (ADA, still open for mp-mine): e4-settings row regroup (above); e4-tickets pass-card look (the Upcoming / Past split stays out, see the twin run above); CN¥ vs ¥ in EN (cross-screen money formatter, ds-consistency; en-US `CN¥` is the system CNY symbol and avoids reading as JPY).

## Continue 32 (11-28, half-hourly run): t5-order-center vs the MP entry

Merged `origin/ui/combined-r7` (conflicts: other lanes' receipts and `Localizable.xcstrings` taken from combined-r7; the only branch-only key, `region.usLoginPending`, was removed upstream by P0-5 and is unused). The sweep in `docs/sweeps/latest` is still build ffeef67c7 and the brief has no coordinator notes after 07:05 for mp-mine. Screens checked: `docs/sweeps/latest/mp-mine/zh-Hans-t5-order-center.jpg`. CN¥ vs ¥ (ADA cross-screen): the mine screens already use the shared formatter; the hand-built "¥" paths the audit names are `E1CommerceComponents.swift` / `MPParityPassSession.swift` (mp-activity, see For other lanes).

| ADA row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| t5-order-center (P1): pre-filled order number + 查询 row on a deep-link page (form-like); "check the MP list" | `subpackageMember/components/cy/order-center-entry/index.wxml:1-16`: a deep-link entry with no input; `wx:if id` shows `cy-scene-member-order-detail` in place; otherwise loading / `cy-empty` (title + one action) / summary card (title, status, 金额, 订单号 `user-select`, 创建时间) + 联系客服. The order *list* is 我的订单 (`scene-member-order-history`, already its own row above) | `App/OrderCenterEntryView.swift` | C | **Fixed (extends the twin run's continue 31 row above, which hid the field).** Opened from a link (`subpackageMember/orderinfo?outTradeNo=`), the page has no number field and no 查询 row, as the MP. A registration order shows its order detail in place (no extra "open registration" row). The failure state is a `ContentUnavailableView` (MP copy + 重试), loading sits on a clear row. Order number is selectable (MP `user-select`). The number field stays only for the native 设置 → 订单查询 entry (no number to start from); it submits from the keyboard (`.submitLabel(.search)`). |

For other lanes: mp-activity — ADA currency row: `E1CommerceComponents.swift:116` and `MPParityPassSession.swift:335` build "¥" by hand; use `MemberBalanceDisplay.text` / `LocaleDisplay.money`.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: e4-settings row regroup (needs row-only entry APIs + simulator check), e4-tickets pass-card look, `CharacterCardReadbackView` byte pin.

## Continue 33 (11-28, hourly run): e4-settings account row (ADA)

Branch fast-forwarded to `origin/ui/combined-r7` (8952067e9). The brief's 07:45 sweep has no mp-mine rows; `fix/1128b-club-mine` holds planning-audit #10–#14, #18, #29, #30 (not taken here). Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg` (build 3348aa51f), `en-e4-settings.jpg`.

| ADA row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| e4-settings: the account row is a grey "S" lettermark while Me shows the photo; level reads "Level 3 · City explorer" (EN) / "Lv.3 · 城市探索者" (ZH) vs Me "Lv.3 City explorer" / "Lv.3 城市探索者" | MP `pages/shezhi/shezhi.wxml:14` 个人资料 cell; Me identity card `cy/profile/index.wxml` avatar with `d_profile` fallback | `App/SettingsView.swift` `SettingsAccountCard`, new `SettingsAccountAvatar`; `Resources/Localizable.xcstrings` `settings.account.subtitle %lld` | C | **Fixed.** The row draws the user-info `avatar` (same read Settings already makes, `homeAccount(from:).avatar`, https only via `MemberIdentityCardSection.remoteAvatarURL`) over the MP default `d_profile`, like the Me card; no lettermark. Merchant view keeps `icon_lc_store`. Level line is now one string with the Me card: `Lv.%lld City explorer` / `Lv.%lld 城市探索者`. "Become a merchant" is already behind `PlayerLaunch.merchantCenterEnabled` (Release off; DEBUG sweep shows it). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: e4-settings row regroup (needs row-only entry APIs + simulator check), e4-tickets pass-card look, `CharacterCardReadbackView` byte pin.

## Continue 34 (11-28, hourly run): e4-tickets pass card (ADA)

Merged `origin/ui/combined-r7` (clean, 22 files). The sweep in `docs/sweeps/latest` is still build 3348aa51f and the brief has no mp-mine rows after 07:05. Screens checked: `docs/sweeps/latest/mp-mine/zh-Hans-e4-tickets.jpg` (two plain rows with grey `ticket` glyph tiles, 60 % of the page empty).

| ADA row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| e4-tickets (P1): two plain rows with placeholder glyph tiles; "nothing looks like a pass" | MP `subpackageMember/signup/index.wxml:57-70`: each ticket is one big card, cover (`wImg`, else `/images/cover-route.svg`) on the card, title · sub · F13 tag, tap opens the code | `App/TicketWalletView.swift` `TicketWalletRow`, new `TicketWalletPerforation`, ticket `ForEach` | B | **Fixed (closes the continue 31/32/33 Not done "pass-card look").** Each ticket is its own inset-grouped section: a full-width cover band (132 pt, 72 pt at AX sizes) with the MP route illustration when there is no cover — the same band and fallback as the pass sheet (`TicketPassSheet.header`), so wallet and pass are one object — then a dashed perforation hairline (`.separator`), then the unchanged MP facts (F13 tag, title, date, place, sub-line). Identifiers, navigation, locked/dimmed rules and order unchanged. Still no Upcoming / Past split (MP has none, continue 30 row). Add to Apple Wallet: no pkpass from the backend. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0** (`test_w2_04_ticket_wallet` detail-first pin made indentation-tolerant: the rows moved into per-ticket Sections).

Not done: e4-settings row regroup (needs row-only entry APIs + simulator check), `CharacterCardReadbackView` byte pin. Coordinator: please re-sweep `e4-tickets` (zh-Hans + en, and AX5 if a11y-dt adds it).

## Continue 35 (11-28, half-hourly run): e4-tickets session line (MP P-27)

Rebased onto the twin run's continue 34 (pass cards). No new mp-mine rows in the brief after 07:45 (the 12:25 AI items go to `fix/1128c-*`). P2-5b (Apple full name) is closed upstream: `1b9caf4ee` sends `givenName` / `familyName` from `AuthChannelAppleButton` to `POST /api/login/apple`. Screens checked: `docs/sweeps/latest/mp-mine/zh-Hans-e4-tickets.jpg`, `en-e4-tickets.jpg` (build 3348aa51f): the session ticket reads only 示例活动票 · 场次.

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember/signup/index.js` `walletCard` / `sessionLine` (P-27): a session card reads「M月D日 HH:mm · 地点」; only without a start time 场次 · 剩 N 天; upcoming keeps the type | `App/TicketWalletView.swift` `TicketWalletSubline.head`, new `TicketWalletTicket.walletSessionLine`; `App/TicketWalletFixtureSupport.swift` | ✓ (card line) | B | **Fixed.** The session ticket sub-line is the start (Beijing time, in the user's locale: 5月1日 19:30 / May 1, 7:30 PM) · place, as the MP; the separate place line is hidden when it is already in the session line (no duplicate). Route tickets, upcoming tickets and sessions without a start time are unchanged. The fixture session ticket now has a start time and place (西湖文化广场 / West Lake Culture Square) so the sweep shows the line. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: e4-settings row regroup (needs row-only entry APIs + simulator check), `CharacterCardReadbackView` byte pin.

## Continue 36 (11-28, hourly run): e4-settings row regroup (ADA)

Merged `origin/ui/combined-r7` (clean). No new mp-mine rows in the brief (the 12:25 AI items go to `fix/1128c-*`). Sweep still build 3348aa51f; screen checked: `docs/sweeps/latest/mp-mine/zh-Hans-e4-settings.jpg` — every row (城瘾玩法, 位置共享管理, AI 对话记录, 投诉建议 …) is its own card.

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `pages/shezhi/shezhi.wxml:9-36` one continuous `sz-menu` | `App/SettingsView.swift` (new `SettingsEntrySection` + `\.settingsGroupedRows`), entries in `SettingsPrivacyLocationView.swift`, `NPCChatDataReadSettingsEntry.swift`, `AccountComplianceViews.swift`, `SettingsPostGovernanceView.swift`, `MemberScoreAppealListView.swift`, `SettingsInvoiceEntry.swift`, `ProfileSettingsFavoritesRoute.swift` | ✓ (same rows, MP order) | C | **Fixed (closes the continue 31–35 Not done "row regroup").** Entries now draw `SettingsEntrySection`: their own Section by default (other hosts and unit tests unchanged), only their rows when the Settings page groups them. Settings groups like iOS Settings: 城瘾玩法 · 我的收藏 · 邀请与收益; 隐私与定位 · 位置共享管理 · AI 对话记录 · 营销消息与优惠券 · 帖文处置与申诉; 投诉建议 · 我的申诉 · 我的举报 · 发票 / 订单查询. Row order, identifiers, tints, sheets and destinations unchanged. Legal / 注销 / 关于 (`SettingsSupportSections`) and the app-only rows keep their sections. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**. `tools/check_personal_location_share.py` has 3 failures before and after this change (not ours).

Not done: `CharacterCardReadbackView` byte pin. Coordinator: please re-sweep `e4-settings` (zh-Hans + en) to confirm the grouped sections render as one list per group.

## Continue 37 (11-28, hourly run): d2-me identity card hairlines

Merged `origin/ui/combined-r7` (clean). Brief rows after 07:45 for mp-mine: the 13:15 "成为商家" Settings row goes to K12 (`cursor/1128-merchant-gate`), so skipped; the 13:15 票夹 "generic grey ticket glyph" note is from build 0446d1c4f, which predates our pass cards (`27099b8ae`, continue 34; now in combined-r7) — please re-sweep `e4-tickets`. Screens checked: `docs/sweeps/latest/mp-mine/zh-Hans-d2-me.jpg`, `en-d2-me.jpg`.

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` identity card (wxml hero → name/level/city → 好友/关注/粉丝 → actions) | `App/MemberHomeHeader.swift` `MemberIdentityCardSection`, new `MemberCardSeparatorEdge` | ✓ (unchanged order) | B | **Fixed.** The card's list hairlines started at two different insets (under the city text ≈165 pt, then under 好友 ≈80 pt), so the card looked broken into pieces. The identity row, streak row, assets row and counters row now start their separator at the row's leading edge (`.alignmentGuide(.listRowSeparatorLeading)`, the same pattern as `OrderLifecycleView`), so every hairline in the card has one inset. No content, order or identifier change. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: `CharacterCardReadbackView` byte pin. Coordinator: please re-sweep `d2-me` and `e4-tickets`.

## Continue 38 (11-28, half-hourly run): fixture names in the 13:03 sweep

Merged `origin/ui/combined-r7` (46 commits, clean). The 13:15 coordinator rows for mp-mine are closed (ticket glyph → pass cards in continue 34; 成为商家 belongs to Cursor K12). Every MP page in `pages/member/*` and `subpackageMember/*` already has a row in this receipt, so this run re-scans the sweep. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg` (build 0446d1c4f): the public profile header reads "Synthetic medal owner" and the ticket wallet reads "Sample exploration ticket" / "Sample activity ticket".

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` (own public profile, `e4-self-medals`) | `App/ProfileSelfMedalsFixture.swift`, `Tests/AppUITests/ProfileSelfMedalsFlowTests.swift` | ✓ (unchanged) | B | **Fixed (fixture).** The owner is Lin Yu / 林雨, the same member as `d2-me`; the medals read Hangzhou city medal / 杭州城市勋章 and City walker / 城市漫步者 in the UI language. UI tests read the new English names. |
| `subpackageMember/signup` (`e4-tickets`, detail) | `App/TicketWalletFixtureSupport.swift`, `Tests/AppUITests/TicketWalletFlowTests.swift`, `Tests/AppUITests/RoamEnrolledChaptersFlowTests.swift` | ✓ (unchanged) | B | **Fixed (fixture; closes the continue 30 Not done "Sample … ticket").** The fixture reader maps the Core synthetic names to real ticket names in both languages (West Lake Night Walk / 西湖夜游探索票, Riverside Night Ride / 滨江夜骑活动票, …). Core keeps its synthetic JSON for Core tests. |

For other lanes: `App/DesignFixtures/E2Fixtures.swift` `E2ChaptersHost` (mp-roam, 我的章节) decodes the Core JSON directly, so it still shows "Sample … ticket"; it could read through `TicketWalletFixtureReader`.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: `CharacterCardReadbackView` byte pin. Coordinator: please re-sweep `e4-self-medals` and `e4-tickets` (en + zh-Hans).

## Continue 39 (11-28, hourly run): planning-audit mine rows (`audit/1128-plan` domain "mine")

Merged `origin/ui/combined-r7` (49 commits, clean). No B lane branch exists yet (`mp/r3-mine-b`), so nothing to skip. The only Not done row (`CharacterCardReadbackView` byte pin) is still blocked. Sweep unchanged (build 0446d1c4f); re-checked `docs/sweeps/latest/mp-mine/zh-Hans-e4-wallet-balance.jpg` (raw `2026-11-06 18:20:00`: already fixed upstream by ds-consistency `72011dadb`, zh drops server seconds), `zh-Hans-d2-me.jpg`, `en-e4-self-medals.jpg` (predates continue 38), `en-t5-order-center.jpg`, `en-e5b-badge-wall.jpg`: no new mp-mine issue. This run takes the planning audit's mine table (O-xx) that no fix worker owns (`fix/1128b-club-mine` has O-08 withdrawal popup and O-14b invite list; O-02/O-05/O-07 are mp-activity).

| Audit row | MP source | Native file | Level | Result |
|---|---|---|---|---|
| O-01 order state classifier vs MP `utils/order-status.js` | `summarizeOrderState`, `orderClockNow` (U-033) | `Core/ProfileOrderHistoryFilter.swift` | C | **Already ported** (gap #28: cancelTime, topicCompleted, exploreProgress, serverNow, whole-day end, pass rules, refunded beats 人工售后). **Fixed now:** `showsUnusedPass` compared the start with the device clock while `historyState` used `serverNow`, so a phone whose clock is behind read 未开始 where the MP reads 可使用. It now uses `serverNow ?? now`. Test: `ProfileOrderHistoryFilterTests.testUnusedSelfPlayPassReadsReadyInsteadOfInProgress` (served pass case). |
| O-17 new participant cannot be created as default | `pages/addressinfo/addressinfo.js:28` (`isDefault: 0` on create), `.wxml` has no default switch | `Core/ProfileParticipantTransport.swift:54` | C | **Kept as MP.** The MP create always sends `isDefault: 0` (no control on the page; only edit keeps the loaded value), which is exactly what the app sends and admits. No change. |
| O-21b Me card reads "Lv.N" without 城市探索者 | `profile/index.wxml:69` | `App/MemberHomeHeader.swift` | B | **Already done**: the sweep shows `Lv.3 城市探索者` / `Lv.3 City explorer` (`zh-Hans-d2-me.jpg`, `en-e4-settings.jpg`). |
| 我的资产 card at ¥0 with no ledger rows (MP 1121 N5) | `profile/index.wxml` `pc-asset wx:if="!(balanceText === '0.00' && balanceFlowCount === 0)"`, `index.js loadUsageCounts` (`/api/user/balance/list` page 1) | `App/AccountView.swift` `mineTabSections`, new `MemberAssetsBalanceRow` + `MemberAssetsLedgerCountTask` | B | **Fixed.** The 账户余额 row folds away only for a known ¥0.00 balance with a known-empty 余额流水 (read through the existing wallet-history reader and its admitted `pageNum=1&pageSize=20` shape, re-read on every pull). An unread balance or a failed / unconfigured ledger read keeps the row at ¥0 (MP "没拉到照常出", P-49). The 我的资产 header and 通行证与礼品 stay, as in the MP. Typed `ViewModifier`, no untyped closure in the long body. Test: `Tests/AppUnitTests/MemberAssetsBalanceFoldTests.swift`. The `d2-me` fixture keeps its own static ¥0.00 row. |
| O-22 creator apply / reapply | none: no MP file calls `/api/creator/apply` or `/api/creator/center` (only `docs/architecture/current-api-inventory.md:89` names the removed `role/center` page) | `Core/CreatorApplication.swift`, `App/CreatorApplicationView.swift` | C | **Kept off (OWNER RULE: the MP decides what exists).** The submit grant stays nil, as pinned by `RuntimeDependencyTests:83` and `test_runtime_dependency_wiring.py:37`. Coordinator: if the owner wants creator apply in the app, it is a new feature, not MP parity. |
| O-11c activity edit from 我的项目 | `subpackageA/pages/myproject/index.js:508,580` | `App/MyProjectActivityEditEntry.swift` | C | **Done upstream** by `fix/1128b-social` #27 (`9ee19bd5a`). |
| O-04 order detail host card + rules table | `scene-member-order-detail/index.wxml:327-332` (`organizerLabel：name` text, refund prose) | `App/ProfileOrdersView.swift` | C | **Kept as MP**: the MP has text only; no table added. |
| O-03 hide participations 1 week after end | `subpackageMember/mycanyu` has no such filter | `App/PlayerJourneyViews.swift` | C | **Kept as MP** (product decision; the audit notes the MP does not do it either). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Not done: `CharacterCardReadbackView` byte pin. O-10 (stamp album server read) = P1-23, owned by mp-roam / `fix/1128b-maps`. Coordinator: please add `d2-me` with an empty ledger to a later sweep once a fixture reader exists.

## Continue 40 (11-28, half-hourly run): settings sub-sheets without a row

Merged `origin/ui/combined-r7` (68 commits, clean). Sweep unchanged (build 0446d1c4f, `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`); no coordinator notes for mp-mine after 13:15 (the 成为商家 row is K12, `cursor/1128-merchant-gate`; the 票夹 glyph was closed in continue 33). B lane (`mp/r3-mine-b` run 1) finished two A rows, marked here: the `ai-chat-records` clear-count toast **(B lane)** and the `scene-share-invite` copy + 分享链接 **(B lane)**. The `CharacterCardReadbackView` byte pin, P2-5c and the rows the B lane reviewed and left (pass-unlock, order-detail 场次已开始 note → mp-activity `TeamCreateView`) are unchanged. This run takes the three `pages/shezhi/components/*` pages that had no row.

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `pages/shezhi/components/privacy-sheet` (隐私与定位) | `App/SettingsPrivacyLocationView.swift` | body → 《用户隐私保护指引》 → **更多隐私设置** (城市定位与更多隐私设置) → 附近的人位置分享 → 漫游定位 | C | **Fixed (order).** The own-media link (the MP's 更多隐私设置 target) sat last, after 漫游定位 and the app-only session holds. It now follows the home-city section, so the page reads body → guide → home city + own media → presence → roam, as the MP. Identifiers and destinations unchanged (`SettingsPrivacyLocationFlowTests` find `member.privacy.media` by id). |
| `pages/shezhi/components/post-governance` (帖文处置与申诉) | `App/SettingsPostGovernanceView.swift` | intro 复核前的处置不是最终结论 → states (loading / 登录 / 错误+重试 / 暂无) → rows (type · state, target · time · 至, note, 复核说明, 提交申诉 form) → 加载更多 | C | **Fixed.** The appeal form lacked the MP counter `{{reason.length}}/{{reasonMax}}`; it now shows `N/500` (footnote, monospaced digits, VoiceOver "N of 500 characters", id `settings.postGov.count`) on the same row as 取消 / 提交. Everything else was already present. Not done: the MP `pendingUnknown` warning (上次申诉的提交结果未确认…) needs the local pending-appeal store the MP keeps; the native submit has no such record yet. |
| `pages/shezhi/components/marketing-consent` (营销消息与优惠券) | `App/AccountComplianceViews.swift` (`.marketing`) | loading / error+重试 / empty 还没有商家消息 / per-merchant group (logo or initial + name, 站内活动消息 and 商家优惠券 switches) / inline 未更新 error | C | **Already ported** (B-MK rows: logo tile `merchantLogo` with initial fallback, two switches per merchant, saving disables all). No change. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

Not done: `CharacterCardReadbackView` byte pin; post-governance `pendingUnknown` warning.

## Continue 41 (11-28, hourly run): post-governance pending-appeal warning

Merged `origin/ui/combined-r7` (clean). B lane (`mp/r3-mine-b`) unchanged since run 1 (`c4f3c4744`), nothing new to mark. Top open row after the blocked `CharacterCardReadbackView` byte pin: the continue 40 post-governance `pendingUnknown` warning.

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `pages/shezhi/components/post-governance` `pg-warn` `pendingUnknown` (wxml:16, js `_withPending` / `unknown()`) | `App/SettingsPostGovernanceView.swift`, `Core/SquareGovernanceCoordinator.swift` (`dispatched(_:snapshot:)`), `Resources/Localizable.xcstrings`, `Tests/CoreTests/SquareGovernanceTests.swift` | ✓ (row warning added in MP place: after 复核说明, before the appeal action) | C | **Fixed (closes the continue 40 Not done row).** The MP keeps a local appeal intent and warns on a row whose appeal went out but the server still shows none. Native already keeps the same account-scoped record (`SquareGovernanceJournal`); the coordinator now exposes a read-only `dispatched(_:snapshot:)`, and a row that is still appealable but already dispatched shows an orange footnote (id `settings.postGov.pending.<id>`) instead of 提交申诉. Copy differs from the MP on purpose: the native journal never re-sends an unknown dispatch (security design, "no automatic unlock"), so the MP's "可以再次提交（不会重复提交）" would promise a dead button (OWNER RULE 2); the row says 上次申诉的提交结果未确认，下拉刷新再次核对. After an unknown submit the sheet now follows MP `unknown()`: closes the form, shows 提交结果未确认，正在确认…, reads back, and clears the notice when the row no longer takes an appeal, else 没有查到这条申诉，请稍后下拉刷新确认. (Before, the form stayed open with the old "submit again" notice, and a second submit always failed with `outcomeLocked`.) Test: `testDispatchedReadsTheJournalForThePendingAppealRow`. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

Not done: `CharacterCardReadbackView` byte pin (needs the pin owner).

## Continue 42 (11-28, half-hourly run): appeal refusal releases the row (MP `rejected`)

Merged `origin/ui/combined-r7` (clean). Sweep unchanged (build 0446d1c4f), every mp-mine coordinator finding is closed. B lane run 2 (`c5acc598b`) did the continue 41 `pendingUnknown` row in parallel: same result, nothing more to mark (B lane). Its "For other lanes / Core owner" note is in this area, so this run takes it.

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `pages/shezhi/components/post-governance` submit (`index.js:138-149`: body code ≠ 200 → `settle('rejected')` except 409 → `unknown()`; HTTP 4xx except 408/409 → `rejected`; else `unknown()`) | `Core/SquareGovernanceService.swift` (`appealOutcome`, `dispatch(release:)`), `Core/SquareGovernanceCoordinator.swift` (`SquareGovernanceJournal.remove`), `Core/SquareGovernanceSyntheticFixtures.swift` (`mutationReply`), `Tests/CoreTests/SquareGovernanceTests.swift` | ✓ (unchanged) | C | **Fixed.** Before, the device journal claimed `appeal:<id>` before dispatch and never released it, so a definite refusal (e.g. 400 reason invalid) left the row showing 提交申请 that always failed with `outcomeLocked` and the continue 41 pending warning forever. Now an appeal refused definitely releases the claim (the form stays open with 申诉未提交, as the MP `done(requestError)`), and a 409 (an appeal already exists) reads back like an unknown result. Unknown / 5xx / 408 / transport failures stay locked (no automatic unlock). Other governance actions unchanged. Tests: `testDefiniteAppealRefusalReleasesTheRowLikeTheMP`, `testAppealConflictAndServerErrorStayLocked`. |

Not done: `CharacterCardReadbackView` byte pin (needs the pin owner). The refusal notice is the fixed 申诉未提交 copy; the MP shows the server `msg` (`requestError`), which needs the failure to carry it.

## Continue 43 (11-28, hourly run): order detail 场次已开始 (A half)

Merged `origin/ui/combined-r7` (clean). Half split per the coordinator 15:45 rule (same split the B lane fixed in its run 3): open rows in file order 1 `CharacterCardReadbackView` byte pin · 2 `scene-member-order-detail` 场次已开始 note · 3 `pass-unlock` gated reveal | 4 P2-5c · 5 post-governance refusal `msg`. **A half = 1–3.** Row 5 is done **(B lane)** (`mp/r3-mine-b` run 3, `43ea0bc2c`): `appealRefused(message:)` shows the filtered server `msg`.

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `components/cy/scene-member-order-detail` 和队友一起出发 (wxml:126-145; js:1118-1125 `teamStarted = teamOpen && !(startMs > now)`, js:591 `teamInviteOnly \|\| teamStarted ? 1 : null`) | `Core/ProfileContracts.swift` (`teamStarted(nowMilliseconds:)`, `teamStartedNow`), `App/ProfileOrderSourceDetailSections.swift`, `App/SessionTeamViews.swift`, `App/TeamCreateView.swift`, `Resources/Localizable.xcstrings` `orderDetail.team.started`, `Tests/CoreTests/ProfileContractTests.swift` | ✓ (note added in MP place: in the team card, before 叫上队友) | B | **Fixed (closes the continue 18 Not done row).** The order computes the MP `teamStarted` from the activity `startDate` with the shared MP `toTimestamp` (`MoneyParityTime.timestamp`; no readable start counts as started, as the MP's `NaN`). When started, the order detail shows 场次已开始，只能建仅邀请队伍。/ "This session has started, so you can only create an invite-only team." above 叫上队友 (id `profile.order.teamStarted`), and the team-create step opened from it has no 仅邀请可加入 switch and creates the team invite-only (MP sends `joinMode` 1). `TeamCreateView` gets a defaulted `sessionStarted` parameter, so its other callers (mp-activity routes, fixtures) are unchanged. Test: `testOrderTeamStartedFollowsTheMiniProgramStartTime`. |
| `components/cy/pass-unlock` (market/pass post-purchase reveal; wxml `pu__skip` on every step but the last, `pu__dots`, 继续 / 完成; js reduced motion = end state at once) | `App/PassMarketViews.swift` `PassUnlockStepsView` | ✓ (pages 已到账 / 可玩主题 / 有效期 / 同行 from `PassUnlockStep`, unchanged) | A | **Partly fixed (row 3; the continue 18 row said "no native reveal", but `PassUnlockStepsView` exists).** Added the MP 跳过 (top trailing, `.borderless`, hidden on the last step, id `passDetail.unlock.skip`, ends the reveal like 完成) and a step transition (push from trailing, opacity under Reduce Motion, like the MP reduced path); the success haptic per step stays. Not done, still gated: the reveal is only reachable after a self-use PAID order and `MPCommerceGate.purchasesEnabled` is false (virtual-goods purchase off this release), so no native `unlockSteps` builder is wired and the 同行 step has no 邀请同伴 action yet (needs `primaryRegistrationId` from the order reply → journey seats). Build these when the owner turns pass purchase on. |

For other lanes (mp-activity): `OrderLifecycleView.swift:189` (registration order lifecycle, `detail.teamOpen`) opens team creation without the started rule; pass `sessionStarted:` there the same way if that screen should follow the MP order detail.

A half (rows 1–3): row 2 fixed, row 3 partly fixed (rest gated by `MPCommerceGate`), row 1 (`CharacterCardReadbackView` byte pin) still blocked on the pin owner. **Half done**; run stops here per the 15:45 split rule.

## Continue 44 (11-28, half-hourly run): ticket wallet cover fallback visible again

Merged `origin/ui/combined-r7` (clean). No K50 `cursor-k50-p*` receipts exist yet, and the brief has no mp-mine coordinator rows after 13:15. Half split at run start: open rows in file order 1 `CharacterCardReadbackView` byte pin (pin still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` still false) | 3 P2-5c (backend / legal). All three are still blocked, and every MP page in the area already has a row. So this run fixes what the sweep shows. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg` (build c4e43841a): `e4-tickets` pass cards show an empty grey band with a single dot where the cover goes.

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember/signup` wallet card cover (wxml:67-69 `wc__im` with `wImg`, else `wc__im--illus cy-cover-fb` + `/images/cover-route.svg`; app.wxss:285 `cy-cover-fb` gradient) | `App/TicketWalletView.swift` `TicketWalletRow.coverBand`, `App/TicketPassSheet.swift` `header`, `App/E1CommerceComponents.swift` `E1CoverArt` | ✓ (cover, else route illustration; unchanged order) | B | **Fixed.** The MP art is white (made for the dark player theme); on the native light `bgSurfaceSubtle` / `.quaternary` tile at 50 % opacity only its dark pin hole showed, which read as a broken image. Both the wallet pass and the pass sheet now use the shared `E1CoverArt` (as the registration sheet does: cover URL, else the `cy-cover-fb` gradient tile with the illustration), and `E1CoverArt` draws a non-filling fallback as a template in `textPlaceholder`, so it is visible in light and dark. Two private cover implementations are gone (one design system). |

For the coordinator: `ia-passport` in the mp-mine sheet is still the black launch screen (same fixture wait as the 15:50 roam note).
For other lanes (mp-activity): the registration sheet uses the same `E1CoverArt` fallback, so its no-cover thumbnail now shows the tinted route illustration too.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. Open rows unchanged (1–3 blocked). **Half done**; run stops here per the 15:45 split rule.

## Continue 45 (11-28, hourly run): A half still blocked

Merged `origin/ui/combined-r7` (clean). No `docs/release/receipts/cursor-k50-p*.md` on any branch yet, so there are no K50 `lane-layout` rows for mp-mine. Sweep unchanged (build c4e43841a, checked in continue 44); no mp-mine coordinator rows after 13:15. B lane run 4 changed nothing to mark.

Half split at run start (open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `MPCommerceGate.purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change this run.

Gates: generate_project no change, check_scaffold PASS (log redaction failed once while four gates ran in parallel, PASS on rerun), a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done**; run stops here per the 15:45 split rule.

## Continue 46 (11-28, half-hourly run): Settings 投诉建议 row reads "Feedback"

Merged `origin/ui/combined-r7` (clean). Still no `docs/release/receipts/cursor-k50-p*.md` on any branch, so no K50 `lane-layout` rows for mp-mine; the 17:30 sweep has no mp-mine rows. Half split at run start: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c. A half (1–2) still blocked. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg` (build 2fc0feb24).

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `pages/shezhi` 投诉建议 row (`en-e4-settings`) | `Resources/Localizable.xcstrings` `profile.complaint.title`, `投诉建议` | ✓ (unchanged) | C | **Fixed.** The en row read "Complaints &": the K27 en-length shortening (`90663aed1`) cut "Complaints & feedback" to fit the 2.2× zh budget (投诉建议 = 17.6). Now "Feedback" in both keys (fits the budget, plain US English; the pushed page keeps its own title "Complaints & feedback", whose zh key 投诉与建议 has room). `tools/check_en_strings.py`: 11 problems before and after (none in these keys). |

Checked, no change: zh balance-ledger times `2026-11-06 18:20` follow the owner-approved zh `yyyy-MM-dd HH:mm` (`Core/LocaleDisplay.swift:8`); ticket-wallet grey bands are from a build before continue 44 (`511b2f751` is not in 2fc0feb24); 成为商家 belongs to K12.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; A half rows 1–2 still blocked.

## Continue 47 (11-28, hourly run): en 票夹 reads "Tickets"; public-profile head separator

Merged `origin/ui/combined-r7` (clean). Still no `docs/release/receipts/cursor-k50-p*.md` on any branch, and the brief has no new mp-mine coordinator rows after 13:15 (the 17:30 sweep covers mp-states / mp-nav). Half split at run start: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c. A half (1–2) still blocked. Screens checked: `docs/sweeps/latest/mp-mine/en-d2-me.jpg`, `zh-Hans-e4-member.jpg`, `en-e4-self-medals.jpg` (build 2fc0feb24).

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `cy/profile` `pc-actions` 票夹 + `subpackageMember/signup` title (`en-d2-me`: the button reads "Ticket") | `Resources/MemberProfile.xcstrings` `member.card.tickets`; `Resources/Localizable.xcstrings` `ticketWallet.title`, `contextSelfPlay.tickets`, `ticketWallet.number` | ✓ (unchanged) | B | **Fixed.** The K27 en-length pass (`90663aed1`) cut "Ticket wallet" to the singular "Ticket" (a wallet of one ticket) and 票号 to "Ticket" too, so the wallet detail had two rows that could both read "Ticket". Now 票夹 = "Tickets" (7 ≤ 8.8 budget) on the Me button, the wallet title and the self-play link, and 票号 = "Ticket #". `AcceptTicketsFlowTests` expected the pre-K27 "Ticket wallet" title (already failing after K27); now "Tickets". |
| `cy/profile` identity head, public profile (`en-e4-self-medals`) | `App/SocialPublicProfileView.swift` head row | ✓ (unchanged) | B | **Fixed.** The list separator under the avatar + name began at the name text, over empty space, above the 分享身份卡 row; `.alignmentGuide(.listRowSeparatorLeading) { _ in 0 }` puts it at the card edge like the other card separators. |

Also synced `Resources/ContextPublishingLocalizations.fragment.json` (`contextSelfPlay.tickets`), which `test_contextual_publishing_groupb` compares with the catalog.

Checked, no change: en balance "CN¥0.00" is the en-US system format for CNY (zh shows ¥).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**, check_en_strings 11 problems (unchanged). **Half done**; A half rows 1–2 still blocked.

## Continue 48 (11-28, half-hourly run): badge-wall sweep shows the shipped page

Merged `origin/ui/combined-r7` (clean). Still no `docs/release/receipts/cursor-k50-p*.md` on any branch; the 17:30 and 18:30 sweeps have no mp-mine rows. Half split at run start: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c. A half (1–2) still blocked. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-e5b-badge-wall.jpg` (build b954de71c; continue 47 "Tickets" is not in that build yet).

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember` badge wall (`en-e5b-badge-wall`, also `a11y-badges-ax5`): bare page, tiny 已点亮 / 未解锁 captions and the ring at the screen edge, unlike every other Me sub-page | `App/DesignFixtures/E5bFixtures.swift` `E5bBadgeWallFixture`, `App/DesignFixtures/AlbumFixtures.swift` `AlbumBadgeFixtureReader(identityRows:)` | ✓ (ring + counts → 已点亮 → 未解锁, unchanged) | B | **Fixed (fixture).** The shot was a hand-built copy of the wall in a `ScrollView`, never shipped. The fixture now mounts the real `ObjectBadgeWallView` (inset-grouped List with section headers, as `d4-badges` shows) on the same bilingual six badges, so the sweep and the AX5 variant show the page players get. Debug only; no product code changed. |

Checked, no change: ticket rows (`e4-tickets`) show the MP route illustration when there is no cover (continue 44, MP `cover-route.svg`); session tickets carry time · place on the sub-line without a calendar glyph, as the MP `sessionLine`.

Coordinator: please re-sweep `e5b-badge-wall` and `a11y-badges-ax5`.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; A half rows 1–2 still blocked.

## Continue 49 (11-28, hourly run): A half still blocked

Merged `origin/ui/combined-r7` (73 commits, clean). Still no `docs/release/receipts/cursor-k50-p*.md` on any branch and no K50 `lane-layout` rows for mp-mine; the brief has no mp-mine coordinator rows after 13:15 (18:30 sweep = mp-club / mp-journey). B lane run 6 changed nothing to mark. Half split at run start: 1 `CharacterCardReadbackView` byte pin (still pinned in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `MPCommerceGate.purchasesEnabled = false`) | 3 P2-5c. A half (1–2) still blocked. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg` (build b954de71c, same build as continue 48): no new mp-mine issue (成为商家 row = K12).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; run stops here per the 15:45 split rule.

Coordinator: the A half stays blocked until the pin owner releases `CharacterCardReadbackView` or the owner turns pass purchase on; re-sweep `e5b-badge-wall`, `a11y-badges-ax5` and `d2-me` ("Tickets") once continue 47/48 are in a build.

## Continue 50 (11-28, half-hourly run): A half still blocked

Merged `origin/ui/combined-r7` (114 files, clean). K50 receipts on combined-r7 are only the release series (`cursor-k50-r01/03/04/08/09/10`); none has a `lane-layout` or mp-mine row, and there are still no `cursor-k50-p*` parity receipts. The brief has no mp-mine coordinator rows after 13:15 (latest sweep still build b954de71c, already checked in continue 48/49). B lane run 6 changed nothing to mark. Half split at run start: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`) | 3 P2-5c. A half (1–2) still blocked.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; run stops here per the 15:45 split rule.

Coordinator: same asks as continue 49 (release the `CharacterCardReadbackView` pin or turn pass purchase on; re-sweep `e5b-badge-wall`, `a11y-badges-ax5`, `d2-me`).

## Continue 51 (11-28, hourly run): badge wall drops the toolbar ↻

Merged `origin/ui/combined-r7` (211 files, clean). Still no `docs/release/receipts/cursor-k50-p*.md` on any branch, so no K50 `lane-layout` rows for mp-mine; the brief has no mp-mine coordinator rows after 13:15 (18:30 sweep = mp-club / mp-journey). B lane run 7 changed nothing to mark. Half split at run start: 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `MPCommerceGate.purchasesEnabled = false`) | 3 P2-5c. A half (1–2) still blocked. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg` (new build 5b16a41b8).

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageP3/pages/badge-wall/index` (`en-e5b-badge-wall`, `zh-Hans-e5b-badge-wall`: a ↻ capsule top-right of 我的徽章) | `App/ObjectBadgeViews.swift` `ObjectBadgeWallView` | ✓ (ring + counts → 已点亮 → 未解锁, unchanged) | B | **Fixed.** The MP wall has no refresh control, and the native wall already refreshes by pull (`ProfileReadScreen.refreshable`). The ↻ came from the shared `ProfileReadScreen` default; the wall now sets `profileReadShowsRefreshButton = false` like the orders pages (FIN-16-8, pull only), so the nav bar carries only the title, as on every other Me sub-page. |

Checked, no change: en 票夹 reads "Ticket wallet" again: the en-layout lane restored it on purpose (`8889f8489`, run 40) and it fits one line in the sweep, so mp-mine keeps their wording (English copy is their lane). Public profile empty 推文 = MP `cy-empty title="还没有帖文"` with no CTA (wxml:277), so no action is added. Badge totals agree (passport 3 of 6 = wall ring 3 / 6). zh order time `2026-11-14 10:00` is the owner-approved zh format.

Gates: generate_project no change, check_scaffold ran (summary line only), a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; A half rows 1–2 still blocked.

Coordinator: re-sweep `e5b-badge-wall` / `a11y-badges-ax5` (no ↻ in the nav bar).

## Continue 52 (11-28, half-hourly run): e4-self-medals opens on 成就

Merged `origin/ui/combined-r7` (clean; brings `docs/mp-pages/`). No `docs/release/receipts/cursor-k60-a*.md` or `cursor-k50-p*.md` on any branch yet, so no K60/K50 `lane-layout` rows for mp-mine; the brief has no mp-mine coordinator rows after 13:15; the Contract cleanup table has no [mp-mine] row. B lane run 7 changed nothing to mark. A half rows 1–2 (`CharacterCardReadbackView` byte pin · `pass-unlock` rest) still blocked. `docs/mp-pages/pages/member/index/index.md` matches the shipped guest copy (登录后查看我的主页). MP `subpackageMember` pages without a row are components owned by other areas (npc → journey, roam-poi → roam, play-activity / coop-invite → activity, merchant-correction → merchant, out) or hosted by play (`scene-game-coupon-wallet`; the Me 我的优惠券 page is `coupon-wallet`, row above). Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg` (build 620ee83b0; predates continue 51, so the badge wall ↻ still shows there).

| MP page | Native file | MP sections | Level | Fixed now |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` public 成就 tab (`*-e4-self-medals.jpg`: the medals fixture opens on 帖文 and shows only 还没有帖文, so the sweep never shows a medal) | `App/ProfileSelfMedalsFixture.swift` `ProfileSelfMedalsFixtureHost`, `App/DesignFixtures/DesignFixtureRegistry.swift` | ✓ (帖文 / 成就 / 关于, unchanged; 帖文 stays the default tab, MP `activeTab`) | B | **Fixed (fixture).** The host takes `initialTab` and passes it to `SocialPublicProfileView` (same `initialTab` the `?tab=` deep link uses); the `e4-self-medals` sweep id passes `achievements`, so the shot shows the medals. UI tests keep the default (nil → 帖文). Debug only. |

Gates: generate_project no change, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**; A half rows 1–2 still blocked.

Coordinator: re-sweep `e4-self-medals` (opens on 成就) and `e5b-badge-wall` (no ↻).

## Continue 53 (11-28, hourly run)

Merged `origin/ui/combined-r7` (8dccab524; brings the B lane run 8 ticket-cover fix). K50 receipts on `origin/cursor/1128-k50-p01..p03` have no mp-mine `lane-layout` rows (p01 lists `pages/member/index/index` signed-out as already matching); no `cursor-k60-a*` receipts exist yet. Sweep unchanged (build 620ee83b0); re-checked `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`: nothing new beyond the 20:40 rows.

B lane run 8: 20:40 ticket-wallet cover row **done (B lane)** (`walletHTTPSCoverURL` upgrades `http://` OSS covers). 20:40 "Me: apply P44" is in progress there (waiting on the coordinator call: P44 vs OWNER RULE item 2, the MP has no records / badge rows above the tabs).

Half split at run start (open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c (backend / legal) · 4 20:40 P44 (B lane, coordinator call). **A half = rows 1–2, both still blocked**; no code change this run.

Gates: generate_project no change, check_scaffold ran, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done**; run stops here per the 15:45 split rule. Coordinator: answer the B lane's P44 question (does P44 override the MP order for 我的?).

## Continue 54 (11-28, half-hourly run)

Merged `origin/ui/combined-r7` (8dd98efc6; brings `cursor-k50-p03.md`). K50 receipts p01–p03 have no mp-mine `lane-layout` rows; no `cursor-k60-a*` receipts exist yet. The brief's newest sweep (21:30, build 8dccab524) is mp-roam / mp-home only, so no new mp-mine coordinator rows; the Contract cleanup table still has no [mp-mine] row. B lane: no new commit since run 8, nothing to mark.

Half split at run start (open rows in file order): 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c (backend / legal) · 4 20:40 P44 (B lane, coordinator call). **A half = rows 1–2, both still blocked**; no code change this run.

Gates: generate_project no change, a11y lint 0 new; no Swift touched this run.

**Half done**; run stops here per the 15:45 split rule. Coordinator: unblock row 1 (release the byte pin) or row 2 (turn pass purchase on), and answer the B lane's P44 question; until then the mp-mine A runs have nothing in their half.

## Continue 55 (11-28, hourly run)

Merged `origin/ui/combined-r7` (f2154c521, fast-forward). K50 receipts are still p01–p03 only (no mp-mine `lane-layout` rows); no `cursor-k60-a*` receipts exist. Newest sweep is still build 8dccab524 (21:30 rows = mp-roam / mp-home); no new mp-mine coordinator rows. B lane: no commit since run 8.

Half split at run start: 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c · 4 20:40 P44 (B lane, coordinator call). **A half = rows 1–2, both still blocked**; no code change.

Gates: generate_project no change, design consistency PASS; no Swift touched. **Half done**; run stops per the 15:45 split rule.

## Continue 56 (11-28, half-hourly run): public-profile 成就 count reads 已点亮勋章

Merged `origin/ui/combined-r7` (c6cb00e69, fast-forward). Brief: the 22:30 sweep rows are mp-club / mp-states only, no new mp-mine coordinator rows; the Contract cleanup table still has no [mp-mine] row. B lane run 9 (`ab145ca6e`, not yet in combined-r7): **20:40 "Me (en): apply P44" done (B lane)** (records + badge rows above the tabs in `App/MemberRecordsSection.swift`). Coordinator: re-sweep `d2-me` once B run 9 is merged.

Half split at run start (open rows in file order): 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked.** Every MP page in the area already has a row, so this run fixes what the sweep shows. Screens checked: `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg` (build c6cb00e69).

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` TAB 成就 (wxml:334-340: 勋章 pile, aria "收集册 · 勋章，已点亮 N 枚") | `Resources/Localizable.xcstrings` + `Resources/ProfileSelfMedalsLocalizations.fragment.json` `profile.selfMedals.loadedCount` (view `App/ProfileSelfMedalsSection.swift` unchanged) | ✓ (count unchanged, MP place) | C | **Fixed.** Sweep `en-e4-self-medals.jpg` / `zh-Hans-e4-self-medals.jpg` labelled the one number "Medals loaded" / 已加载勋章, which reads like debug text. Now MP copy: 已点亮勋章 / "Medals earned". Same key, so contract checks and UI tests (ids) are unchanged. |
| same, "Refresh medals" / 刷新勋章 link row under the medal list | `App/ProfileSelfMedalsSection.swift` | — | — | **Not done.** P30 asks for pull-to-refresh instead of a refresh row (as for Posts at 05:35). The button is pinned by `Tests/ContractChecks/test_profile_self_medals.py::test_refresh_and_empty_available` and `ProfileSelfMedalsFlowTests.testSuccessfulEmptyRefreshReplacesOldMedals` (taps `profile.selfMedals.refresh`); moving it to `.refreshable` on the public-profile list needs both tests rewritten. Next A run (it is the first open row after 1–2 blocked). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**, `test_profile_self_medals.py` OK. **Half done**; A half rows 1–2 still blocked.

## Continue 57 (11-28, hourly run)

Merged `origin/ui/combined-r7` (c0c30b746). Brief: no mp-mine coordinator rows after 20:40 (21:30 = roam / home, 22:30 = club / states); Contract cleanup table has no [mp-mine] row. K50 receipts p01–p03 have no mp-mine `lane-layout` rows; no `cursor-k60-a*` receipts exist. Sweep unchanged (build c6cb00e69, already checked in continue 56).

B lane run 10 (`bdaf9d974`): continue 56 "Refresh medals / 刷新勋章 link row" **done (B lane)** (pull-down via `refreshTrigger`, no refresh row).

Half split at run start (open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change.

Gates: no Swift touched. **Half done**; run stops per the 15:45 split rule. Coordinator: unblock row 1 or 2, or post new mp-mine sweep rows (re-sweep `d2-me` and `e4-self-medals` once B runs 9–10 are merged).

## Continue 58 (11-28, hourly run)

Merged `origin/ui/combined-r7` (6778563ac). Brief: no mp-mine coordinator rows after 20:40 (21:30 = roam / home, 22:30 = club / states); no [mp-mine] Contract cleanup row. K50 receipts p01–p03 have no mp-mine `lane-layout` rows; no `cursor-k60-a*` receipts exist. B lane: no commit since run 10.

New sweep build 6778563ac (23:19Z, includes B runs 9–10). Checked `docs/sweeps/latest/mp-mine/sheet-en.jpg` and `sheet-zh-Hans.jpg`: `d2-me` / `e4-member` now show Records (7.7 mi · 5 walks · 3 stamps) and Badges 3 of 6 above the tabs, with "···" in the card corner and two equal buttons (P44 and 23:20 rows closed). `e4-self-medals` opens on 成就 with 已点亮勋章 / "Medals earned" 2 and no refresh row. `e5b-badge-wall` light, 3 / 6 ring matching the Me badge row. Ledger / order lookup keep `yyyy-MM-dd HH:mm` in zh and a formatted date in en (project rule, `SettingsPostGovernanceView.swift:55`). Settings "Become a merchant" is the DEBUG build (20:40 "not a bug"). Ticket wallet placeholder art is accepted until covers load (20:40). **No new findings.**

Half split at run start: 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change.

Gates: no Swift touched. **Half done**; run stops per the 15:45 split rule. Coordinator: unblock row 1 or 2, or post new mp-mine rows; the mp-mine sheets for 6778563ac look clean.

## Continue 59 (11-28, half-hourly run)

Merged `origin/ui/combined-r7` (6778563ac; no file changes, only merge commits). Brief unchanged since continue 58 (handoff-r2 f0ec48eec): no mp-mine coordinator rows after 20:40, no [mp-mine] Contract cleanup row. Sweep still build 6778563ac (checked clean in continue 58). B lane: no new commit.

Half split at run start: 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change.

Gates: no Swift touched. **Half done**; run stops per the 15:45 split rule.

## Continue 60 (11-29, hourly run)

Merged `origin/ui/combined-r7` (30 files, clean). Brief unchanged for mp-mine: the 23:40 sweep rows are mp-journey / a11y-dt only, no new mp-mine coordinator rows after 20:40, no [mp-mine] Contract cleanup row. K50 receipts p01–p03 have no mp-mine `lane-layout` rows; no `cursor-k60-a*` receipts on any branch. Sweep still build 6778563ac (checked clean in continue 58). B lane run 11 (`f7f1edb9f`): nothing new to mark.

Half split at run start: 1 `CharacterCardReadbackView` byte pin (still in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`) · 2 `pass-unlock` rest (`App/MPParityKit.swift:12` `purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change.

Gates: no Swift touched; design consistency PASS. **Half done**; run stops per the 15:45 split rule.

## Continue 61 (11-29, hourly run)

Merged `origin/ui/combined-r7` (75 files, clean). Brief: the 00:30 sweep rows are mp-club / mp-states only, so there are no new mp-mine coordinator rows after 20:40 and no [mp-mine] Contract cleanup row. K50 receipts p01–p03 have no mp-mine `lane-layout` rows, and no `cursor-k60-a*` receipts exist. B lane run 11: nothing new to mark. Every `pages/member/*` / `subpackageMember/*` MP page already has a row in this receipt or the B receipt.

Half split at run start: rows 1 `CharacterCardReadbackView` byte pin and 2 `pass-unlock` rest are in the A half, row 3 P2-5c is in the B half. Rows 1 and 2 are still blocked, so this run re-scanned the new sweep (build beb1e5567, `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`):

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` 成就 passport overview (票夹 / 账户收益 / 消息 → 印章 → 徽章) | `App/PassportView.swift` `PassportOverviewContent.actions` | ✓ (order unchanged) | C | **Fixed.** In `zh-Hans-ia-passport.jpg` / `en-ia-passport.jpg`, the hairline under the action capsules started ~75 pt in, under the first capsule's label, with nothing above it on the left. The row now uses `.alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }`, so the hairline starts at the row edge like the 印章 / 徽章 one below it. |
| checked, no change: zh 余额流水 / 订单查询 dates read `2026-11-06 18:20` while en reads `Nov 6, 2026 at 6:20 PM` | `Core/LocaleDisplay.swift` `civil` | — | — | By design: Chinese keeps the MP `yyyy-MM-dd HH:mm` shape (Core rule, not lane code). |
| checked, no change: 个人主页 成就 lists 2 勋章 (杭州城市勋章, 城市漫步者) while Me / 我的徽章 show 3 徽章 | `App/ProfileSelfMedalsFixture.swift` | — | — | Different MP data (medal list vs badge-wall identities). `ProfileSelfMedalsFlowTests` pins the medal names. |

Gates: generate_project no change, check_scaffold (scope line, no failure), a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. A half rows 1–2 are still blocked.

## Continue 62 (11-29, half-hourly run)

combined-r7 already merged in continue 61 (twin run). Brief (handoff-r2 c52246261): the 00:30 sweep rows are mp-club / mp-states only; the 23:40 "My badges AX5 counts" row stays with a11y-dt; no [mp-mine] Contract cleanup row. B lane: no commit since run 11.

New principles P48 / P49 (c63fb8b89). P49 names My badges and the Me trophy shelf, so both were checked against the new sweep (build beb1e5567, `mp-mine/en-e5b-badge-wall.jpg`, `sheet-en.jpg`, `sheet-zh-Hans.jpg`):
- Locked badges are already the same silhouette, desaturated and dimmed, with the unlock condition as a caption, and earned badges show their date (P24 work, `ObjectBadgeTileArtwork(locked:)`). The "New" chip already exists (`ObjectBadgeViews.swift`, unlocked within 7 days and unopened). Grouping is 已点亮 / 未解锁, as in the MP.
- The one difference is the summary: P49 asks for a single header line, but the wall shows the MP ring with two count rows (MP `badge-wall` content, OWNER RULE). The AX5 fix for that same header is the a11y-dt 23:40 row. **Left as is**, to avoid a collision and keep the MP content. Coordinator: say if P49 should replace the MP ring.

Half split at run start: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`purchasesEnabled = false`) | 3 P2-5c (backend / legal). **A half = rows 1–2, both still blocked**; no code change.

Gates: no Swift touched; generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done**.

## Continue 63 (11-29, hourly run): K50 page parity, A half part 1

Merged `origin/ui/combined-r7` (202 files, clean). The 00:40 re-plan moves the K50 rows for each lane's own MP pages to the lanes. `docs/mp-pages/` has 30 mp-mine specs (`pages/member/index` + 29 `subpackageMember/*`). Neither this receipt nor `mp-mine-b-r3.md` had a K50 row yet, so the split is by half in file order: **A = rows 1–15** (`pages/member/index` … `market/library`), B = rows 16–30 (`market/membership` … `tixianjilu`). The 01:20-sweep rows are not mp-mine. The earlier A-half rows (`CharacterCardReadbackView` byte pin, `pass-unlock` rest) are still blocked.

| K50 page | Native file | MP sections (spec + wxml) | Level | Result |
|---|---|---|---|---|
| K50 `pages/member/index/index` | `App/AccountView.swift` (profile component) | ✓ identity → 好友/关注/粉丝 → [开始探索][票夹][···] → 项目/帖文/成就/关于 (rows continue 1–62) | B | **done** (no new gap) |
| K50 `subpackageMember/appeal-mine/index` | `App/MemberScoreAppealListView.swift` | ✓ login state → 账号信誉 row (sheet 正常/受限) → loading / 申诉记录加载失败+重试 / 还没有申诉记录 → chips 全部/处理中/已有结论 → per-tab empty → rows (title · tag · sub) → 已经到底了 | C | **done** (matches wxml order and copy) |
| K50 `subpackageMember/character/index` | `App/CharacterCardReadbackView.swift` | ✓ (earlier `character` row) | B | **done**, except the refresh-section position (byte pin, A-half row 1) |
| K50 `subpackageMember/complaint/index` | `App/ProfileComplaintPreparationView.swift` | login / denied / loading / 可投诉活动加载失败 / 暂无可投诉的活动 / form (活动 · 类型 · 内容 500 · 联系方式 · 提交投诉) → 我的处理进展 + 刷新进展 | C | **gap → fixed.** The MP shows 我的处理进展 only when `!readAccess` (wxml:85), so it is hidden on the 登录后发起投诉与查看进展 and 当前身份不能发起投诉 states. Native drew the progress section under those states too (with its own "unavailable" line). It is now hidden for `.signIn` / `.denied`; a topics read failure still shows it, as the MP does. Kept: the app's one-line footer 仅限已报名并支付的活动… (pinned by `AcceptComplaintFlowTests` as the fixture marker). |
| K50 `subpackageMember/coupon-qr/index` | `App/CouponCodeView.swift` | ✓ notmine 这张券不在你的券包里 · 返回 → missing-param 返回 → 还没到可用时间 · {start} 起可用 · 重新获取 → live code (name, Ns 后自动刷新, 刷新二维码) → 核销状态暂未更新 → result card (name, description, 有效期至 on expired only) → 已核销 + time / 该券已过期 / 该券已失效 | B | **done** (earlier `coupon-qr` row + mp-states poll line) |
| K50 `subpackageMember/coupon-wallet/index` | `App/AccountCollectionCouponsView.swift` | spec empty (page wraps the wallet component; rows continue 1–2) | B | **done** |
| K50 `subpackageMember/coupon/coupon` | `CouponManagementView` | publisher-scoped | — | **deferred-merchant** (continue 1 row) |
| K50 `subpackageMember/free-explore/index` | `App/FreeExplore*` | pass benefits page (reserve / swap / reviews are merchant-facing) | B | **done** in the `mp-journey-r3` receipt (continue 1 note); no mp-mine change |
| K50 `subpackageMember/invoice-titles/index` | `App/InvoiceLaunchTitlesView.swift` | login / 发票功能暂未开放 → 上次保存结果未确认 → loading / 发票抬头加载失败 / 还没有发票抬头 → rows (name, line, 编辑, delete) → footer 新增发票抬头 | C | **gap → fixed.** The MP puts the unconfirmed-save warning first (wxml:13), above the loading / error / empty states; native drew the empty `ContentUnavailableView` above it. Moved the warning above the empty state; rows, footer and identifiers unchanged. `test_subpackage_member_invoice_titles_index.py` OK. |

Gates: generate_project no change, check_scaffold (scope line, no failure), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS.

Next run: K50 rows 9–11, 13–15 (`invoice-apply`, `invoice-detail`, `invoice-title-edit`, `invoice`, `market/gift`, `market/library`).

## Continue 64 (11-29, half-hourly run): K50 page parity, A half part 2

Merged `origin/ui/combined-r7` (38 files, clean). Brief (handoff-r2 fdd94996a): the 00:55 and 01:30 sweeps have no mp-mine row, and there is no [mp-mine] Contract cleanup row. The earlier A-half rows (`CharacterCardReadbackView` byte pin, `pass-unlock` rest) are still blocked.

| K50 page | Native file | MP sections (spec + wxml) | Level | Result |
|---|---|---|---|---|
| K50 `subpackageMember/invoice-apply/index` | `App/InvoiceLaunchApplyView.swift` | login / 发票功能暂未开放 / skeleton / 开票信息加载失败 → 发票抬头 row (or 还没有发票抬头 · 新增抬头) → groups 开票单位 · name / 暂不可申请 + 全选本单位 → checkbox rows (name · amount) → 暂无可开票订单 → 开票金额 (已选订单 N 笔, 总计) → bottom bar (未确认 / 50 笔上限 / 申请未提交 notice + 提交申请) → sheet 选择发票抬头 + 管理发票抬头 | C | **done** (order, copy and states match) |
| K50 `subpackageMember/invoice-detail/index` | `App/InvoiceLaunchDetailView.swift` | states → state notice (撤回结果未确认 / 开具中 / 已开具 / 驳回 + 原因 / 暂停 / 已撤回) → 发票信息 (抬头, 类型, 税号, 开票单位, 发票号 + 开具时间 when issued) → 包含订单 + 开票金额 → 撤回申请 / 重新申请 / 刷新 / 联系客服 | C | **done** |
| K50 `subpackageMember/invoice-title-edit/index` | `App/InvoiceLaunchTitleEditor.swift` | states → form (抬头类型* 单位/个人, 抬头名称* 100, 税号* 20 for COMPANY, 设为默认) → `address-save-state` (保存结果未确认 / 发票抬头未保存) → 保存 | C | **gap → fixed.** The MP puts the unconfirmed-save notice after the form (wxml `address-save-state`, below `.add`); native drew it above the form. Moved it under the form, before the refusal notice; id `invoice.title.pendingRequest` unchanged. 保存 stays the nav-bar confirmation action (NAT-6). |
| K50 `subpackageMember/invoice/index` | `App/InvoiceLaunchHistoryView.swift`, `Resources/InvoiceLaunchUI.xcstrings` | states → chip tabs → recovery banners → list states → card (发票申请 · status → 单位/个人 tag + tax (only with a type) → title → 申请于 → issuer · N 笔订单 → 开票金额 + 撤回申请 / 查看详情) → footer 管理抬头 / 申请开票 | C | **gap → fixed.** The card head lacked the MP 发票申请 label (new key `historyCardKind`: 发票申请 / "Invoice application", status now trails it), and the 单位/个人 + tax line sat under the title and showed 个人抬头 even with no type. It now comes before the title and only when `titleType` is set, as `wx:if="{{item.titleType}}"`. |
| K50 `subpackageMember/market/gift/index` | `App/PassMarketViews.swift`, `App/MPParityKit.swift` | missing → hero (gift / check, title) → 返回 / 领取 / 查看, code mode input + 兑换 | B | **done** (earlier rows 141, 145). Still open from row 145: the 兑换码 guest path (Core `ChannelRedeemSource.status(token:)`). |
| K50 `subpackageMember/market/library/index` | `App/PassMembershipViews.swift` | kinds tabs → skeleton / error + 重试 / 这一类还没有主题 → cards (cover, ¥0 可玩, city, title, data, tags) | B | **done** (earlier rows 81, 147) |

A half of K50 (rows 1–15) is done. Remaining A-half rows: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (gated), 兑换码 guest path (Core).

Gates: generate_project no change, check_scaffold (scope line, no failure), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS.

Next run: no Not done row is open in the A half. Re-scan the `docs/sweeps/latest/mp-mine` sheets when a new mp-mine sweep lands; otherwise pick a `subpackageMember` component page with no row (B half rows 16–30 belong to `mp/r3-mine-b`).

## Continue 65 (11-29, hourly run): 兑换码 guest path

Merged `origin/ui/combined-r7` (clean). This run started at the same time as continue 64 and built the same two invoice fixes; continue 64 was pushed first, so this run's copy was dropped (no duplicate commit). No new mp-mine sweep or coordinator row since 13:15 / 20:40.

| Row | MP | Native file | Level | Result |
|---|---|---|---|---|
| `market/gift?mode=code` 兑换码 guest path (open since row 145) | `subpackageMember/market/gift/index.js` `loadCodeStatus` (GET `/api/channel/redeem/status`, sent before login) → field + 兑换 → `redeemCode` `ensureLoginFor('登录后即可兑换')` | `Core/ChannelRedeemSource.swift` `status(token: String?)`, `App/PassMarketViews.swift` `PlatformCodeRedeemPage` | B | **gap → fixed.** A guest used to get only the 登录后即可兑换 line with no field: Core refused the status read without a token. A guest now reads the status without `Authorization` (a present but malformed token is still refused), so the field and 兑换 show as in the MP. Tapping 兑换 while signed out shows 登录后即可兑换 and opens sign-in (`PlayerJourneySignInBridge`), keeping the typed code. A missing runtime base URL now reads 兑换码暂不可用 (MP `fail` branch) instead of the sign-in line. Test: `WP08HostTipSurfaceTests.testRedeemStatusGuestReadOmitsAuthorization`. |

A half has no open row left except the two blocked ones (`CharacterCardReadbackView` byte pin, `pass-unlock` rest, gated by `MPCommerceGate.purchasesEnabled = false`).

Gates: generate_project no change, check_scaffold (scope line, no failure), a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

## Continue 66 (11-29, hourly run): sweep d70797fe2 re-check

Merged `origin/ui/combined-r7` (138 files, clean). Brief: the 01:30 sweep rows are mp-activity only, so there is no new mp-mine coordinator row and no [mp-mine] Contract cleanup row. K50 receipts p01–p03 have no mp-mine `lane-layout` rows, and no `cursor-k60-a*` receipts exist. B lane `cf7cd93e8` (K50 `myinvite`, B half): nothing to mark here. The A half has only the two blocked rows left (`CharacterCardReadbackView` byte pin, `pass-unlock` rest), so this run re-checked the new sweep (build d70797fe2, `docs/sweeps/latest/mp-mine/sheet-en.jpg`, `sheet-zh-Hans.jpg`, `en-d2-me.jpg`).

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` 我的 trophy shelf (P44 / P49: earned badges, then the next locked one with its condition) | `App/MemberRecordsSection.swift` `badgeRow`, `badgeObject` | ✓ (order unchanged: records → badges → tabs) | B | **Fixed.** In `en-d2-me.jpg` the fourth tile, the locked next goal, was cut at the scroll edge ("Ten Spot", "Check in a…"), so the one badge P44 asks to explain was the one you could not read. With at most four badges and a non-accessibility text size, the tiles now share the row width (`HStack`, each `.frame(maxWidth: .infinity)`), and the condition may use three lines. With five or more badges, or at AX sizes, the row still scrolls with the fixed 80 / 112 pt tiles. Identifiers, actions and VoiceOver values unchanged. |
| checked, no change: ticket wallet covers are the grey route placeholder for both fixture tickets | `App/TicketWalletView.swift` | — | — | The fixture tickets have no cover, so the MP fallback `/images/cover-route.svg` is correct (20:40 note: placeholder only when there is no image). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. A half: only the two blocked rows remain.

## Continue 67 (11-29, half-hourly run): ticket wallet fixture dates (coordinator 02:15)

Merged `origin/ui/combined-r7` (clean). Coordinator sweep 11-29 02:15 (build d70797fe2) has one mp-mine row; no [mp-mine] Contract cleanup row; B lane is "half done".

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember/signup` 票夹 (`e4-tickets`), coordinator 02:15 P3: "West Lake Night Walk" dated Apr 20, 2030 | `App/TicketWalletFixtureSupport.swift` (`fixtureDay`, `fixtureSessionStart`) | ✓ (unchanged) | B | **Fixed (fixture).** The app fixture reader now maps the Core synthetic `2030-04-20` (participate date, chapter redeemed time in the detail) to 2026-11-28 and the session start to 2026-12-05 19:30, near the fixture "today". Core keeps its synthetic JSON for Core tests; no UI test asserts the old dates. Coordinator: please re-sweep `e4-tickets` (en + zh-Hans). |

A half: only the two blocked rows remain (`CharacterCardReadbackView` byte pin, `pass-unlock` rest, gated).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS.

## Continue 68 (11-29, hourly run): k60-states hand-off rows (P42 loading), A half

Merged `origin/ui/combined-r7` (fast-forward, nothing to merge). Brief: no new mp-mine coordinator row since 02:15 (closed in continue 67). New input: `origin/mp/r3-k60-states:docs/release/receipts/k60-states-r3.md` batch 1 hands 9 rows `→ mine`, all **P42 page loaders** (a spinner where the page should load with its own redacted row shapes). The k60 lane's shared fix F1 makes `CYSkeleton(variant:label:)` draw each variant's redacted geometry, so screens move to `CYSkeleton` and get the right shapes when F1 merges. Split at the start of this run (15:45 rule): **A half = k60 #5, #15, #19, #20, #24; B half = #27 favorites, #28 coupons, #29 wallet ledgers, #30 order lifecycle** (→ `mp/r3-mine-b`).

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #5 我的 stamps section | `subpackageMember/components/cy/profile` (成就 → 收集册) | `App/PassportView.swift` stamps `case .loading` | B | **Fixed.** `ProgressView` → `CYSkeleton(variant: .card, label: "cy.state.loading")`; id `passport.stamps.loading` and the offline / failed rows unchanged. |
| #15 个人主页 posts | `cy/profile` 帖文 tab | `App/ProfileAuthorPostsSection.swift` first load | B | **Fixed.** `ProgressView("social.loading")` → `CYSkeleton(variant: .feedCard, label: "social.loading")` plus a new id `profile.posts.loading`. The in-place refresh `ProgressView` (`profile.postsRefresh.refreshing`) stays: it is an inline busy state over loaded posts (P10). |
| #19 票夹 | `subpackageMember/signup` | `App/TicketWalletView.swift` | B | **Fixed.** Page loader → `CYSkeleton(variant: .ticket, label: "ticketWallet.loading")`, id `ticketWallet.loading`. Label is now the shared 加载中… / Loading… key (pinned by `test_w2_04_ticket_wallet`), because `CYSkeleton` reads the default table; `mpfresh.ticketWallet.loading` no longer has an App caller. |
| #20 票详情 | `subpackageMember/signup` detail | `App/TicketWalletDetailView.swift` | B | **Fixed.** → `CYSkeleton(variant: .detail, label: "ticketWallet.loading")`, id `ticketWallet.detail.loading`. |
| #24 设置: 隐私与定位 media review, 帖子治理 | `pages/shezhi` subpages | `App/SettingsPrivacyLocationView.swift`, `App/SettingsPostGovernanceView.swift` | C | **Fixed.** Both page loaders → `CYSkeleton(variant: .row, label: "mpd.common.loading")`; ids `member.media.loading` / `settings.postGov.loading` unchanged (the explicit `accessibilityLabel` was dropped: the skeleton's label is the VoiceOver text). **Checked, no change:** `SettingsAboutView.swift:133` is the inline player-code value under the QR card, not a page loader, so its small `ProgressView` stays (P10 inline busy). |

A half: the k60 rows are done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (gated by `MPCommerceGate.purchasesEnabled = false`). Half done for this run.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

## Continue 69 (11-29, half-hourly run): merge + sweep 8b103a0d8 money check

Merged `origin/ui/combined-r7`. One conflict: `App/TicketWalletView.swift` page loader (ds-consistency run 67 added `.listRowBackground(Color.clear)` to the old `ProgressView`; ours is the k60 #19 `CYSkeleton`). Kept the skeleton and added the clear row background. Brief: no new mp-mine coordinator row after 02:15 (closed in continue 67), and no [mp-mine] Contract cleanup row. k60 #27–#30 stay with the B half (continue 68 split).

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember` order-center-entry (`t5-order-center`, `en-t5-order-center.jpg`) 金额 `money.amount(...)` | `App/MemberHomeHeader.swift` `MemberBalanceDisplay` (also used by `OrderCenterEntryView`, `AccountView` 账户余额) | ✓ (order unchanged: title → status → 金额 → 订单号 → 创建时间 → 联系客服) | C | **Fixed.** en showed `CN¥168.00` while the balance ledger on the same sheet shows `¥128.50`. `MemberBalanceDisplay` now formats through the shared `LocaleDisplay.money` (narrow `¥` in every locale, two decimals); zh output is unchanged (`¥560.00`, pinned in `DesignR1MerchantKitTests`). |
| `subpackageMember` withdrawal records (MP L09-023 `moneyText`, `−¥`) | `App/WithdrawalHistoryView.swift` `WithdrawalAmountDisplay` | ✓ | C | **Fixed.** Same `CN¥` formatter in en, with an ASCII hyphen; now `LocaleDisplay.money(_, negative:)` (`−¥12.00`, U+2212 like the ledger; zero stays `¥0.00`). |
| checked, no change: zh 创建时间 `2026-11-14 10:00` | `OrderCenterEntryView` via `LocaleDisplay.civil` | — | — | The shared zh civil shape (MP never shows seconds), the same as the balance ledger rows; en is locale-formatted. |

A half: still only the two blocked rows (`CharacterCardReadbackView` byte pin; `pass-unlock` rest, `MPCommerceGate.purchasesEnabled = false`).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS (after the money fix), contract ratchet 46 failing / baseline 46 / **new 0** (on the merge; the two money edits touch no contract pin). **Half done.**

## Continue 70 (11-29, hourly run): build-breaking conflict markers + public profile badge count

Merged `origin/ui/combined-r7`. **P0 build break found:** the branch tip (`ae4710f2a`) had committed conflict markers (`<<<<<<< HEAD` / `=======` / `>>>>>>>`) in `App/SettingsPrivacyLocationView.swift` (media review loader) and `App/TicketWalletDetailView.swift` (detail loader), left by an earlier merge. The merge took combined-r7's clean version of both files and of `App/TicketWalletView.swift` (the k60 `CYSkeleton` loaders with `.listRowBackground(Color.clear)`, same content as ours). `git grep` finds no conflict marker left in `App`, `Core` or `Tests`. Coordinator: if `ae4710f2a` was merged into `ui/combined-r7` the markers were resolved there already; this branch is clean again.

Brief: no new mp-mine coordinator row after 02:15 (closed in continue 67), no [mp-mine] Contract cleanup row. B lane `1a963cdf7` did k60 #27–#30 (B half), nothing to mark here. Screens checked: `docs/sweeps/latest/mp-mine/sheet-zh-Hans.jpg`, `sheet-en.jpg` (build 8b103a0d8).

| MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| `subpackageMember/components/cy/profile` 成就 tab on the public profile (`e4-self-medals`): 已点亮勋章 **2** (杭州城市勋章, 城市漫步者) for 林雨, while 我的 (`d2-me`, 徽章 3/6), the passport (`ia-passport`, 3 共 6) and the badge wall (`e5b-badge-wall`, 已收集 3) show three badges for the same person (wrong number across screens, OWNER GOAL P0) | `App/ProfileSelfMedalsFixture.swift` | ✓ (unchanged) | B | **Fixed (fixture).** The sweep host (`showsTestControls: false`) now reads the same three badges as the other mine fixtures: 夜猫子 / Night Owl (2026-10-01), 第一枚印章 / First Stamp (2026-09-12), 菜场常客 / Market Regular (2026-08-03), so every screen says 3. UI tests (`ProfileSelfMedalsFlowTests`, default host) keep the city medal rows they read. Coordinator: please re-sweep `e4-self-medals`. |

A half: still only the two blocked rows (`CharacterCardReadbackView` byte pin; `pass-unlock` rest, `MPCommerceGate.purchasesEnabled = false`).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS.

## Continue 71 (11-29, half-hourly run): k60-states batch 2 hand-off rows (P42 loading), A half

Rebased on `origin/mp/r3-mine` (tip `d3d6cdfc3`). Brief: no new mp-mine coordinator row after 02:15, no [mp-mine] Contract cleanup row; latest sweep is still build 8b103a0d8 (checked in continue 70). New input: `k60-states-r3.md` batch 2 hands 7 more rows `→ mine` (#41, #42, #44, #62, #63, #65, #66), all P42 page loaders. Split at run start (15:45 rule): **A half = #41, #42, #44, #62; B half = #63 membership, #65 report/appeal, #66 invite history** (→ `mp/r3-mine-b`).

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #41 成长中心 | `subpackageP3/pages/growthcenter` | `App/GrowthCenterView.swift` | B | **Fixed.** `ProgressView { growth.loading }` → `CYSkeleton(variant: .merchantMetric, label: "growth.loading")` (metric grid, as k60 asks); id `growth.loading` and clear row kept. |
| #42 排行榜 | `…/growthcenter/leaderboard` (MP cy-skeleton list ×3) | `App/GrowthLeaderboardView.swift` | B | **Fixed.** → `CYSkeleton(variant: .row, label: "growth.board.loading")`, new id `growth.board.loading`, clear row. The `:242` name `.lineLimit(1)` ⚠ stays (a11y-dt checks AX5). |
| #44 物件卡 | `subpackageP3/pages/object-cards` | `App/ObjectCardViews.swift` list loader | B | **Fixed.** → `CYSkeleton(variant: .card, label: "objectCards.loading")`, id `objectCards.loading`, clear row. The detail media busy `ProgressView` (`:322`) stays (inline busy, P10). |
| #62 通行证商城 | `subpackageMember/market/passes` | `App/PassMarketViews.swift` `case .loading` | B | **Fixed.** → `CYSkeleton(variant: .card, label: "cy.state.loading")`, id `passMarket.loading` unchanged, clear row. Other `ProgressView`s in the file are inline busy states (quote, claim, steps) and stay. |

No test or contract check pins the old spinners (`grep` over `Tests`, `tools`). A half: these four done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 72 (11-29, hourly run): k60-states batch 3 hand-off rows (P42 loading), A half

Merged `origin/ui/combined-r7` (clean). Brief: no new mp-mine coordinator row after 02:15 (closed in continue 67), no [mp-mine] Contract cleanup row; latest sweep is still build 8b103a0d8 (checked in continue 70). B lane `34d7a1dd4` finished #63 / #65 and marked #66 (B half of batch 2); nothing to mark here. New input: `k60-states-r3.md` batch 3 hands 11 more rows `→ mine` (#84, #88, #89, #91, #95, #96, #97, #98, #99, #100, #101), all P42 page loaders. Split at run start (15:45 rule): **A half = #84, #88, #89, #91, #95, #96; B half = #97 marketing/compliance, #98 about, #99 profile edit, #100 sound settings, #101 legal document** (→ `mp/r3-mine-b`).

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #84 券码 | `subpackageMember/coupon-qr` | `App/CouponCodeView.swift` `.review` + `.loading` | B | **Fixed.** Both `ProgressView { couponCode.loading }` → `CYSkeleton(variant: .ticket, label: "couponCode.loading")`, id `couponCode.loading` kept, clear row (inside the List section). |
| #88 通行证详情 | `subpackageMember/market/pass` | `App/PassMarketViews.swift` detail `case .loading` | B | **Fixed.** Full-page spinner → `ScrollView { CYSkeleton(variant: .detail) }`, id `passDetail.loading` kept. Quote busy (`passDetail.quoteLoading`) stays (inline busy, k60 OK). |
| #89 通行证订单 | `subpackageMember/market/pass-order` | `App/PassMarketViews.swift` order `case .loading` | C | **Fixed.** → `CYSkeleton(variant: .detail)` in its Section, id `passOrder.loading` kept. |
| #91 卡库 | `subpackageMember/market/library` | `App/PassMembershipViews.swift` library `case .loading` | B | **Fixed.** `CYLoadingState(passLibrary.loading)` → `CYSkeleton(variant: .card, label: "passLibrary.loading")`, new id `passLibrary.loading`, clear row. |
| #95 参与人信息 | `pages/address/address` | `App/ProfileParticipantsView.swift` list + detail | C | **Fixed.** List first read → `List { CYSkeleton(variant: .row, label: "participant.form.loadingFirst") }` (id `profile.participants.loading` kept); detail first read (`:379`) → `Form { CYSkeleton(variant: .formSection) }`. The refreshing-above-kept-list spinner stays (inline busy). |
| #96 参与人表单 | `pages/addressinfo/addressinfo` | `App/ParticipantFormView.swift` first read | C | **Fixed.** → `Form { CYSkeleton(variant: .formSection, label: "participant.form.loadingFirst") }`, id `participant.form.loading` kept. Saving / read-back busy rows stay (k60 OK). |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

No test or contract check pins the old spinners (`grep` over `Tests`, `tools`). A half: these six done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 73 (11-29, half-hourly run): no new input, half done

Rebased on `origin/mp/r3-mine` (tip `0ed2ae786`); `origin/ui/combined-r7` has nothing new. Brief: no mp-mine coordinator row after 02:15 (closed in continue 67), no [mp-mine] Contract cleanup row, latest sweep still build 8b103a0d8 (checked in continue 70). `k60-states-r3.md` (tip `a2c07809f`) has no `→ mine` row beyond batch 3; batch 4 is not posted yet. Batch 3 A half (#84, #88, #89, #91, #95, #96) closed in continue 72; B half (#97–#101) belongs to `mp/r3-mine-b` (not done there yet, so not marked here). Other rows that name mine screens (#87 bundle redeem → activity, #92 / #93 roam tools → roam) belong to other lanes.

Compile check on continue 72 (no Swift compiler in the cloud): every new call uses `CYSkeleton(variant:label:)` with a variant that exists (`App/DesignSystem/CYSkeleton.swift:5-13`, `:25`); the new `List { … }` / `Form { … }` wrappers are whole switch-branch bodies, so the `return List` rule doesn't apply.

Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done**: no code change this run (15:45 rule).

## Continue 74 (11-29, hourly run): k60-states batch 4 hand-off rows, A half

Merged `origin/ui/combined-r7` (already up to date). Brief: no new mp-mine coordinator row after 02:15, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 4 (`da287f72f`) hands 6 rows `→ mine`: #107, #108, #128, #129, #130, #131. Split at run start (15:45 rule): **A half = #107, #108, #128; B half = #129 orient score, #130 report detail, #131 coupons (player scope)** (→ `mp/r3-mine-b`).

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #107 隐私保护 | `pages/privacy` | `App/SettingsLegalDocumentView.swift` | C | **Done (B lane)** — closed by the #101 fix in `bb9e0320e` (same loader). |
| #108 注销账号 | `pages/deregister` | `App/AccountComplianceViews.swift` | C | **Done (B lane)** — closed by the #97 first-status-read fix in `bb9e0320e`; `:942` confirm busy row stays (P10). |
| #128 投诉 | `subpackageMember/complaint` | `App/ProfileComplaintPreparationView.swift:109` | C | **Fixed.** First read (`isLoading && topics == nil`) → `CYSkeleton(variant: .formSection, label: "profile.complaint.loadingTopics")`, id `profile.complaint.loading` kept, clear row. A re-read above kept topics stays the inline busy `ProgressView` (P10). |

Note for the coordinator: the batch 4 "Still open" list (#41, #42, #44, #62, #63, #65, #84 `:120`, #88, #89, #91, #95, #101) was checked against `ui/combined-r7`, which does not contain `0ed2ae786` / `bb9e0320e` yet; on `mp/r3-mine` + `mp/r3-mine-b` all of them are skeletons. Merging both branches closes them.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. A half of batch 4 done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 75 (11-29, half-hourly run): no new input, half done

Rebased on `origin/mp/r3-mine` (tip `2d1841c71`); `origin/ui/combined-r7` has nothing new (already merged). Brief tip is still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row, latest sweep still build 8b103a0d8. `k60-states-r3.md` (tip `da287f72f`) has no `→ mine` row after batch 4; batch 4 B half (#129 orient score, #130 report detail, #131 coupons) belongs to `mp/r3-mine-b` (tip `bb9e0320e`, not done there yet, so not marked here).

Pages without a row: every `pages/member*`, `subpackageMember/*`, `pages/shezhi*`, `gerenziliao`, `address*`, `agreement`, `privacy`, `deregister` spec in `docs/mp-pages/` has a row under its short path (K50 continue 63/64, k60 rows, structure rows 27–75); K50 rows 16–30 belong to the B half.

OWNER GOAL P0/P1 scan of the Me files (`App/Account*`, `Profile*`, `Member*`, `PassM*`, `Settings*`, `Coupon*`, `Invoice*`): no `Text("—" / "?" / TODO / Synthetic)` reaches Release. The two English notices (`ProfileEditFixtureSupport.swift:39`, `ProfileParticipationScheduleFixture.swift:24`) are inside `#if DEBUG` UI-test hosts, pinned by `Tests/AppUITests/Profile*FlowTests.swift`, and not in the mp-mine sweep fixtures, so they stay. The empty `Button(role: .cancel) {}` at `MemberAreaPopupSurfaces.swift:30` and `SettingsPrivacyLocationView.swift:322` are dialog cancel actions (the system dismisses them), so they aren't dead controls.

Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done**: no code change this run.

## Continue 76 (11-29, hourly run): k60-states batch 5 hand-off rows (friends), A half

Merged `origin/ui/combined-r7` (already up to date). Brief: no new mp-mine coordinator row after 02:15, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. B lane `1c06b2a9e` closed batch 4 B half (#129 orient score, #130 report detail, #131 coupons): **done (B lane)**. New input: `k60-states-r3.md` batch 5 (`29b08899b`) hands 8 rows `→ mine`: #141–#146, #164, #165. Split at run start (15:45 rule): **A half = #141 friends home, #142 friend directory, #143 friend picker, #144 pending removal; B half = #145 friend metadata, #146 progress card, #164 follow list (F11 + catalog keys), #165 ticket pass sheet** (→ `mp/r3-mine-b`).

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #141 好友 home | Me → 好友 | `App/NativeFriendHomeView.swift` | B | **Fixed.** First read (no friend / incoming / outgoing rows) → `CYSkeleton(variant: .row, label: "cloud31.loading.friends")`, id `friend.loading` kept, clear row; a re-read above kept rows stays the inline busy spinner (P10). The issue `ContentUnavailableView` gets the one action 重试 / Retry (`action.retry` via the kit `CYStateActionButton(style: .primary)`, large prominent, disabled while busy, id `friend.retry`) → `flow.load()`. (k60 named `cy.state.retry`, which isn't in the catalog; `action.retry` has en + zh-Hans.) |
| #142 好友目录 | Me → 好友 → 目录 | `App/NativeFriendDirectoryView.swift:56` | B | **Fixed.** First read (`items.isEmpty`) → `CYSkeleton(.row)`, id kept, clear row; re-read and the detail busy (`:309`) stay inline. |
| #143 选择好友 | picker sheet | `App/NativeFriendPickerView.swift:28` | B | **Fixed.** `busy && visible.isEmpty` → `CYSkeleton(.row, label: "cy.state.loading")`, clear row. |
| #144 待处理删除 | Me → 好友 → 待处理删除 | `App/NativeFriendRemovalView.swift:33` | C | **Fixed.** First read (no relationship and no target row) → `CYSkeleton(.formSection)`, id `friendRemoval.loading` kept; busy while the target is shown (remove / recover) stays the inline spinner (P10). `:51` 没有待处理 stays (k60 ⚠ accepted: back is the nav back). |

No test or contract check pins these spinners or ids (`grep` over `Tests`, `tools`). Compile check: `CYSkeleton(variant:label:)` with existing variants; `ContentUnavailableView { } actions: { }` is the system init; the new branches are plain `if / else` inside existing `Section` / `Form` bodies; no untyped closures added.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS (first try flagged `state action size` on the new Retry; switched to the kit `CYStateActionButton`), contract ratchet 46 failing / baseline 46 / **new 0**. A half of batch 5 done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 77 (11-29, half-hourly run): no new input, half done

Rebased on `origin/mp/r3-mine` (tip `1f44e6c2a`); `origin/ui/combined-r7` (`452279df3`) already merged. Brief tip is still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` (tip `29b08899b`) has no `→ mine` row after batch 5; batch 5 B half (#145, #146, #164, #165) belongs to `mp/r3-mine-b` (tip `1c06b2a9e`, not done there yet, so not marked here). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done**: no code change this run.

## Continue 78 (11-29, hourly run): k60-states #180 (MPGap member mounts), A half

Merged `origin/ui/combined-r7` (already up to date). Brief tip still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. B lane `a6b5a4dd7` closed batch 5 B half (#145 friend metadata, #146 progress card, #164 follow list, #165 ticket pass sheet): **done (B lane)**. Open input: k60 #180 `App/MPGap/**` → by folder; the `Member/` items are mine: `MemberRound4Views:42`, `OrientScoreGapViews:35` (no-action empties). Split at run start (15:45 rule): **A half = `MemberRound4Views:42`; B half = `OrientScoreGapViews:35`** (→ `mp/r3-mine-b`).

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #180 (member) 免费探索套票 catalog-only `free-explore?topicId=` | `subpackageMember/free-explore` | `App/MPGap/Member/MemberRound4Views.swift` `FreeExploreCatalogBundleView` | B | **Fixed.** The empty `ContentUnavailableView("bundle.catalog.empty")` now carries its one action 查看主题 (`bundle.catalog.openTopic` via `CYStateActionButton(style: .primary)` → `onOpenTopic`), and the separate bottom "open topic" section shows only when the merchant list has rows, so the empty page has one action, not a stray button under the empty state (P41). No test pins the view or the key. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Compile check: `ContentUnavailableView { label } actions: { }` is the system init; `CYStateActionButton(style:action:label:)` matches `App/DesignSystem/CYStateKit.swift:249`; the added `if !items.isEmpty` wraps an existing `Section` in the `List` body; no untyped closures. A half of #180 (member) done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 79 (11-29, half-hourly run): k60-states batch 6 hand-off rows, A half

Rebased on `origin/mp/r3-mine` (tip `e075852bf`); `origin/ui/combined-r7` (`452279df3`) already merged. Brief tip still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 6 (`e35082d6f`) hands 7 rows `→ mine` (#188, #196–#199, #208, #209) plus 8 H1 "changed" dead ends. Split at run start (15:45 rule): **A half = #188 friend channel source, #196 3D badge, #197 order center, #198 self growth; B half = #199 weekly points, #208 ticket wallet team, #209 earnings overview** (→ `mp/r3-mine-b`). **H1 (all mine sites) waits:** the fix needs F11 `RouteUnavailableState(identifier:title:)`, which is on `origin/mp/r3-k60-states` but not yet in `origin/ui/combined-r7` (this branch's `App/MemberMissingLinkState.swift` has no `title`); take it after the coordinator merges k60-states. H1 split then: A = `ProfileFollowListView:124`, `SessionObjectCardsView:54`, `ProfileWeeklyPointsSection:126`; B = `SessionWalletCommerceView:149,170`, `TicketWalletTeamView:70,178`.

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #188 好友频道来源 | club channel → members → add friend | `App/NativeFriendChannelSourceEntry.swift` | B | **Fixed.** First read (busy, no member rows) → `CYSkeleton(.row, label: "cy.state.loading")`, clear row; busy above kept rows stays the inline `CYLoadingState` (P10). The plain `Text` rows became states with one action: load failure `d7.channelMembers.loadFailure` → `CYStateLayout(.failure)` + 重试 / Retry (`action.retry` → `source.refresh()`, id `friend.channelSource.retry`); invite expired `d7.friendInvite.expired` → `CYStateLayout(.generic)` + 返回 / Back (`action.back` → `dismiss()`, id `friend.channelSource.back`). The failure state shows only while the source is current, so an expired page shows one state, not two. |
| #196 3D 徽章 | `subpackageP3/pages/badge-3d` | `App/ObjectBadgeWallParityViews.swift:395` | B | **Fixed.** Full-page `ProgressView("badge3d.loading")` → `CYSkeleton(.detail, label: "badge3d.loading")` top-aligned on the same page background; id `objects.badge3d.loading` kept (pinned by `test_object_badge_3d_preview.py`, passes, and `ObjectBadge3DPreviewTests`, which reads the state model, not the view). |
| #197 订单中心 | Me → 订单中心 | `App/OrderCenterEntryView.swift:91` | C | **Fixed.** MP `cy-empty kind="loading"` section → `CYSkeleton(.row, label: "cy.state.loading")`, clear row kept. |
| #198 成长 (Me section) | Me → 成长 | `App/ProfileSelfGrowthSection.swift:40` | B | **Fixed.** `ProgressView("growth.loading")` `minHeight: 88` → `CYSkeleton(.row, label: "growth.loading")` + clear row; id `profile.selfGrowth.loading` kept. |

Compile check: `CYSkeleton(variant:label:)` with existing variants (`App/DesignSystem/CYSkeleton.swift:25`); `CYStateLayout(kind:title:primary:primaryIdentifier:)` matches its memberwise fields (`CYStateKit.swift:126–133`, same call shape as `RouteUnavailableState`); `@Environment(\.dismiss)` added to the private list view; the closures are `() -> Void` with `Task { }` inside. No `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. A half of batch 6 done except H1 (waits for F11 in combined); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 80 (11-29, hourly run): k60 batch 7 #214 + H1 A sites

Merged `origin/mp/r3-mine-b` (`61a733e22`, brings F11 `RouteUnavailableState(title:)`, same text as `origin/mp/r3-k60-states`); `origin/ui/combined-r7` (`452279df3`) already merged. Brief tip still the 04:50 merge notes: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 7 (`2996c619e`) hands one row `→ mine` (#214). Split at run start (15:45 rule): open rows = H1 A sites (`ProfileFollowListView`, `ProfileWeeklyPointsSection:126`, `SessionObjectCardsView:54`; the B lane closed its H1 sites) and #214 → all in the A half.

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| H1 关注/粉丝 → member | follow list → member profile (pushed) | `App/ProfileFollowListView.swift:135` | B | **Fixed.** `ContentUnavailableView("social.changed")` (no action) → F11 `RouteUnavailableState(identifier: "profile.followList.member.changed", title: Text("social.changed"))`: same words, 返回 / Back on the pushed page. |
| H1 物件卡 | Me → 物件卡 (pushed) | `App/SessionObjectCardsView.swift:54` | B | **Fixed.** `CYEmptyState("social.changed")` → F11 `RouteUnavailableState(identifier: "profile.objectCards.changed", title: Text("social.changed"))`. |
| H1 每周积分 `:126` | Me tab section | `App/ProfileWeeklyPointsSection.swift:124` | B | **Accepted, no change.** It is a `Section` inside the Me tab root, not a page: F11 shows no Back on a tab root, and a full-height state inside a List section would break the list. Same reasoning as the B lane's `:111`. |
| #214 提现到银行卡 | wallet → 提现 review sheet | `App/BankWithdrawalView.swift` | C | **Fixed.** The separate busy `Section { ProgressView("wallet.loading") }` after 准备提现 is gone; the busy state is now `CYBusyLabel(busy:)` inside the 准备提现 and 确认提交 buttons (the button that was tapped shows the spinner, P10). The issue line gets 重试 / Retry (`action.retry` → `prepare()`, id `bankWithdrawal.retry` (not `bank.withdrawal.*`, which the catalog test reads as copy keys)) only while a retry can work (`proof == nil && review != nil && available`, no unresolved outcome); after a submit/reject failure the review is cleared, so the player starts over from the form as before. |

No test pins the removed busy section or these empties (`grep` over `Tests`, `tools`: `bank.withdrawal.issue` / `prepare` ids kept). Compile check: `CYBusyLabel(busy:title:)` matches `App/DesignSystem/CYStates.swift:125`; `RouteUnavailableState(identifier:title:)` memberwise with defaults; the new `canRetryPrepare` is a plain computed `Bool` in the same struct as `prepare()`; the Retry closure is `() -> Void` with `Task { }`. No `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0** (first try flagged `test_catalog_covers_bank_text_in_both_languages`: it reads every `"bank.withdrawal.*"` literal as a catalog key, so the Retry id became `bankWithdrawal.retry`), design consistency PASS. A half of batch 7 + H1 done; #209 still waits for `CYSkeleton(labelText:)` in combined (B half); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 81 (11-29, half-hourly run): no new input, area rows complete

Rebased on `origin/mp/r3-mine` (tip `8db33764a`); `origin/ui/combined-r7` (`452279df3`) already merged. Brief tip still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` (tip `2996c619e`, batch 7) has no new `→ mine` row; every `→ mine` row (#5 … #214) has a result in this receipt or `mp-mine-b-r3.md`. Every `docs/mp-pages/subpackageMember/**` and `pages/member/**` spec has a K50 row in one of the two receipts (the six that matched no path key — `mycanyu`, `mycanyuinfo`, `myinvite`, `order`, `orderinfo`, `tixianjilu` — are redirect shells and have rows under their short names). P0/P1 scan of Me-area files: no empty-action buttons other than alert `.cancel` buttons, no Release-visible placeholder copy. Still waiting: #209 `CYSkeleton(labelText:)` (B half, needs k60-states merged into combined); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done**: no code change this run.

## Continue 82 (11-29, hourly run): k60-states batch 8 hand-off rows, A half

Merged `origin/ui/combined-r7` (`452279df3`, already up to date). Brief tip still the 04:50 merge notes: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 8 (`04d24f0fd`) hands 7 rows `→ mine`: #247, #248, #249, #250, #252, #264, #267. Split at run start (15:45 rule): **A half = #247 coop invite sheet, #248 six attributes, #249 identity card, #250 score appeal detail; B half = #252 blacklist, #264 guide templates, #267 withdrawal support** (→ `mp/r3-mine-b`).

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #247 合作邀请 topic pick | Me popup → coop invite sheet | `App/MemberAreaPopupSurfaces.swift:701` | C | **Fixed.** Spinner section → `CYSkeleton(.row, label: "cy.state.loading")`, clear row. The empty `ContentUnavailableView` stays (k60 ✓: choosing nothing closes the sheet). |
| #248 城瘾六维 | Me section | `App/MemberAttributesSection.swift:37` | B | **Fixed.** First read (no attributes) → `CYSkeleton(.row)`, clear row; when the read finished with no attributes and no issue, one secondary line 六维暂未生成 / No attributes yet (same inline `copy(zh, en)` pattern as the section). The issue line + 刷新六维 stay (k60 ⚠ accepted: the refresh button is the retry). |
| #249 我的 identity card | Me header | `App/MemberHomeHeader.swift:248` | B | **Fixed.** Identity spinner → `CYSkeleton(.row, labelText: Text("member.card.loading", tableName: "MemberProfile"))`; id `member.card.loading` kept (`MemberHomePageReadyTests` reads the copy key from the model, not the view). |
| #250 积分申诉详情 | 积分申诉 → detail (pushed) | `App/MemberScoreAppealDetailView.swift:47` | C | **Fixed.** The failure `Label` → kit `CYInlineError(text:retryTitle:retryIdentifier:)` with 重试 / Retry (`action.retry`, id `score.detail.retry`) → `load(readIntent())`, the same read as pull-to-refresh. |

Compile check: `CYSkeleton(variant:label:)` / `(variant:labelText:)` match `App/DesignSystem/CYSkeleton.swift:25,33`; `CYInlineError(text:retryTitle:retryText:retryIdentifier:onRetry:)` matches `CYSharedStates.swift:146` (trailing `() -> Void`); the new `else if` is inside the existing `Section` body. No untyped closures, no `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. A half of batch 8 done; still waiting: #209 (B half); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 83 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `e4a4f5766`); `origin/ui/combined-r7` (`452279df3`) already merged. Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8 (its mp-mine findings, incl. the 02:15 ticket date, are fixed above). `k60-states-r3.md` tip still `04d24f0fd` (batch 8): the A half (#247–#250) is done; #252, #264, #267 are the B half (`mp-mine-b`, tip `1ef1b9752`). Still waiting: #209 (B half); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change, gates not re-run. **Half done.**

## Continue 84 (11-29, hourly run): k60-states batch 9 #274

Merged `origin/ui/combined-r7` (`0b449b080`) and `origin/mp/r3-mine-b` (`0a4cc45ea`: B half of batch 8, #209, and the B lane's fix of #249 to `CYSkeleton(variant:)` + outer `.accessibilityLabel`, done (B lane)). Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 9 (`9e474445b`) hands one row `→ mine` (#274). Split at run start (15:45 rule): one open row → A half.

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #274 我的订单 (profile section) | MP profile `index.wxml:177` 我的订单 | `App/ProfileSelfOrdersSection.swift:55` | B | **Fixed.** First read with nothing on screen and no issue → `CYSkeleton(variant: .ticket, label: "profile.loading")` + clear row; a reload above kept rows (or a retry under a failure state) stays the inline `ProgressView("profile.loading")` (P10). MP order, failure / sign-in / unavailable / empty states unchanged; `test_profile_self_orders.py` pins kept. |

Compile check: `CYSkeleton(variant:label:)` matches `App/DesignSystem/CYSkeleton.swift:25`; `if … { } else if … { }` inside the existing `Section` body; no closures added; no `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Batch 9 `→ mine` done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 85 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `7609ec260`); `origin/ui/combined-r7` (`0b449b080`) and `origin/mp/r3-mine-b` (`0a4cc45ea`) already merged. Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `9e474445b` (batch 9, #274 done above); no `→ mine` row in `k60-contracts` or combined receipts. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change, gates not re-run. **Half done.**

## Continue 86 (11-29, hourly run): k60-states batch 10 hand-off rows, A half

Merged `origin/ui/combined-r7` (`be7df0d03`) and `origin/mp/r3-mine-b` (`fe280cd5e`, run 23: #209 / #249 on `CYSkeleton(labelText:)`, done (B lane)). Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 10 (`6cb75ec46`) hands 4 rows `→ mine`: #306, #319, #331, #332. Split at run start (15:45 rule): **A half = #306 私域主页, #319 指南 host; B half = #331 我的勋章, #332 我的项目** (→ `mp/r3-mine-b`).

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #306 私域主页 | Me → 私域主页 (pushed form) | `App/PrivateHomeView.swift:42` | C | **Fixed.** First read (`phase == .loading && home == nil`) shows `CYSkeleton(variant: .row, label: "privateHome.phase.loading")` with a clear row instead of the bare phase text; every other phase keeps the phase line. Id `privateHome.phase` kept on both branches (no test reads it). |
| #319 指南 host + article | Me → 指南 / 指南文章 (pushed) | `App/ProfileGuideHost.swift:22,42` | B | **Fixed.** Both full-page `ProgressView("social.loading")` → `CYSkeleton(variant: .row, label: "social.loading")` top-aligned with padding, the same F4 form as `SocialAccountComponents.swift:88`. Sign-in / changed states unchanged; `ProfileGuideReadTests` and `test_social_guide_templates.py` read the reader / factory wiring, not the loader. |

Compile check: `CYSkeleton(variant:label:)` matches `App/DesignSystem/CYSkeleton.swift:27`; the new `if … { } else { }` sits inside the existing `Section` body; `Phase.loading` exists (`Core/PrivateHomeCoordinator.swift:6`). No closures added; no `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. A half of batch 10 done; #331 / #332 are the B half; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 87 (11-29, hourly run): no new input, A half done

Merged `origin/ui/combined-r7` (`ae47db24e`, already contains `mp/r3-mine` `b44c93f95`). Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `6cb75ec46` (batch 10): the A half (#306, #319) is done in continue 86; #331 / #332 are the B half (`mp/r3-mine-b`, tip `fe280cd5e`, not done there yet, so not marked here). Batch 11 is not posted yet. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 88 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `33a3d52d6`); merged `origin/ui/combined-r7` (`e1e314682`: Core build fix + `docs/release/design-review-1129.md`). Brief tip now `b9bd8f468` (12:40 section is for k60-* lanes only): no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. The 11-29 hero-screen design review (TestFlight 15) rates **Me "Award-level"** with no open issues. `k60-states-r3.md` tip still `6cb75ec46` (batch 10): A half (#306, #319) done in continue 86; #331 / #332 are the B half (`mp/r3-mine-b`, tip `fe280cd5e`). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 89 (11-29, hourly run): k60 batch 11 has no mine row; batch 10 B half done (B lane)

Merged `origin/ui/combined-r7` (`626669f62`) and `origin/mp/r3-mine-b` (`3ed2f0c1b`, run 24). Brief tip still `b9bd8f468`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 11 (`cac67613c`, #333–#362) hands rows only to roam, club, nav, journey and publish: **no `→ mine` row**. Batch 10 B half: **#331 我的勋章, #332 我的项目 done (B lane)** (`ProfileSelfMedalsSection`, `ProfileSelfProjectsSection` first-read skeletons). F18 (bare `else { ProgressView() }` host loader) scan of Me-area files: the only hits are busy swaps (`SettingsAccountEntries.swift:28` club-host row, P10), image placeholders (`SettingsAboutView.swift:119`, `MemberTemplateDetailView.swift:85`) and a DEBUG fixture host (`OwnedOrderFixtureHost.swift:27`); nothing to change. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 90 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `d98970573`); merged `origin/ui/combined-r7` (`1821d32e7`, clean). Brief tip still `b9bd8f468`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `cac67613c` (batch 11, no `→ mine` row); every earlier `→ mine` row is closed (#267 by the B lane, #274 / #306 / #319 here, #331 / #332 by the B lane). Re-scan of the 135 Me-area files (`Profile*`, `Settings*`, `Wallet*`, `Member*`, `Withdraw*`, `Ticket*`, `Private*`) for `.font(.system(size:))`, `.tracking` / `.kerning` and bare English `Text("…")` literals: no hit. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 91 (11-29, hourly run): Me 当前权益 first-read skeleton; wallet ledger skeleton row background

Merged `origin/ui/combined-r7` (`945e58742`, fast-forward) and `origin/mp/r3-mine-b` (`714ee1f89`, run 25). Brief tip still `b9bd8f468`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 12 (`10f16248c`, #363–#395) hands rows only to journey and roam: **no `→ mine` row**. Every earlier `→ mine` row (#214, #247–#252, #264, #267, #274, #306, #319, #331, #332) is closed in code. All 57 MP `pages/member` / `subpackageMember` wxml pages have a row. Re-scan of the 139 Me-area files for first-read `ProgressView` loaders (k60 F17 shape) found two gaps:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP profile 关于 → 当前权益 (wxml ~533, `buildBenefits`) | `App/MemberHomeHeader.swift` `MemberBenefitsSection` | B (hero: Me) | **Fixed.** `.loading` showed a bare, unlabelled `ProgressView()` (VoiceOver read nothing; P42 never a spinner on a first read). Now `CYSkeleton(variant: .row, labelText: Text("member.card.loading", tableName: "MemberProfile"))` with `.listRowBackground(Color.clear)` (加载中… / Loading…, existing key). Id `member.benefits.loading` kept; no test reads it. |
| MP points / income ledger first page (`cy-skeleton type="list"`) | `App/WalletCommerceViews.swift:596` | C | **Fixed.** The first-page `CYSkeleton(variant: .row, label: "wallet.loading")` had no `.listRowBackground(Color.clear)` (OWNER GOAL loading rule: skeleton inside a List gets a clear row), so it sat in a white grouped cell. Added it. |

Compile check: `CYSkeleton(variant:labelText:)` matches `App/DesignSystem/CYSkeleton.swift:33`; both edits are modifier chains on existing views inside existing `switch` / `if` bodies; no closures added; no `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS.

Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 92 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `5f1a245ad`, continue 91); `origin/ui/combined-r7` (`945e58742`) already contained. Brief tip still `b9bd8f468`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` unchanged since batch 11 (`cac67613c`, no `→ mine` row). P0 re-scan of the non-fixture Me-area files: `fatalError` / `try!` / force-unwrap / `as!` only in UIKit `init?(coder:)` stubs (`ProfileCoverGesturePreview.swift:96`, `ProfileCurrentMediaPreview.swift:422`, never called); empty-action buttons only alert cancel roles (`MemberAreaPopupSurfaces.swift:30`, `SettingsPrivacyLocationView.swift:349`, correct); no bare English `Text("…")` literal. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 93 (11-29, hourly run): k60-states batch 13 #420 (host tips signed-out dead end)

Merged `origin/ui/combined-r7` (`5afaa0689`) and `origin/mp/r3-mine-b` (`40404c660`, run 26). Brief tip now `fceaa6afd` (15:00 raw-string note, k60 lanes only): no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 13 (`48cd820d1`) hands one row `→ mine` (#420). Split at run start (15:45 rule): one open row → A half.

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #420 打赏设置 / 我的打赏 | Me → 账户链接 → host tip config / player tips (pushed) | `App/HostTipViews.swift:32,200` | C | **Fixed.** Signed-out was `CYEmptyState("hostTip.signedOut")` with no action (dead end). Both screens now show `CYStateLayout(kind: .generic, title: Text("hostTip.signedOut"), primary: 登录 / Sign in)` (`mp.common.signIn`, ids `hostTip.config.signIn` / `hostTip.player.signIn`); the action is `rootSignIn.signedOutAction(fallback: rootTabSwitch)`, the same as `CouponManagementView:54`, so it opens root sign-in, or the Me tab when sign-in is not wired; with neither, the state shows without a button (no dead button). Same words; no test reads the removed message ids. |

Compile check: `CYStateLayout(kind:title:primary:primaryIdentifier:)` memberwise (`App/DesignSystem/CYStateKit.swift:125–133`, same shape as `FreeExploreTopicCatalogScreen.swift:59`); `signedOutAction(fallback:)` returns `(() -> Void)?` (`App/RootSignInEnvironment.swift:17`); the helper is a typed computed property returning `(title: LocalizedStringKey, action: () -> Void)?`. No `//` before a closing brace. (`tools/current_ci_manifest.json` hashes this file, but the pin was already stale before this change: on-disk sha `542065e1…` ≠ manifest `9decd3f3…`.)

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Batch 13 `→ mine` done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 94 (11-29, half-hourly run): Settings → About player-code double loader

Rebased on `origin/mp/r3-mine` (tip `e1176f337`, continue 93) and merged `origin/ui/combined-r7` (`80f23f52d`: legal drafts, review login docs, K60 IM webhook tests; nothing in the Me area except `test_mine_p1_15_inviter_binding.py`, which pins mp-nav files). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `48cd820d1` (batch 13; #420 closed in continue 93), no batch 14. Re-scan of the non-fixture Me-area files for unlabelled `ProgressView()`:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP settings 关于 → 玩家码 (player code voucher) | `App/SettingsAboutView.swift` `playerCodeVoucher` | C | **Fixed.** While `.loading`, the 168 pt tile showed a bare unlabelled `ProgressView()` AND the labelled `CYSkeleton(variant: .row, label: "settingsNative.loading")` row sat under it: two loaders, the spinner silent to VoiceOver (P42: one skeleton, never a spinner on a first read). The tile now shows the same `qrcode` placeholder glyph (hidden from VoiceOver) as the error / empty phases, and the skeleton row stays the one labelled loader. Image, error and empty paths unchanged. |

Checked, no change: `ProfileParticipantsView:256` (refresh row, combined with its text label), `ProfileCurrentAvatarView:64` (labelled), `ProfileOrdersView:203` (labelled), `ProfileEditView:765` (inside a labelled `Label`), `SettingsAccountEntries:28` (inline, next to its row label), `MemberTemplateDetailView:85` / `SettingsAboutView` `AsyncImage` placeholders (image loads, the parent carries the label).

Compile check: removed one `if case` branch; the `if let url = phase.imageURL { … } else { … }` chain is the existing one. No `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 95 (11-29, hourly run): k60-states batch 14 #460 (progress privacy first-load skeleton)

Rebased on `origin/mp/r3-mine` (tip `b53e99591`, continue 94); `origin/ui/combined-r7` (`5f12dd20e`) fast-forwards it. Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 14 (`6525f9095`) hands two rows `→ mine`, in file order #460, then the F21 swap of #420. Split at run start (15:45 rule): **#460 → A half**, #420 F21 swap → B half (it also needs `CYSignInRequiredState`, which is only on `mp/r3-k60-states`, not yet in combined; #420 is not a dead end today, it already offers 登录 via `CYStateLayout` from continue 93).

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #460 进度隐私 | Me → settings → privacy → progress privacy (pushed) | `App/NativeProgressPrivacyView.swift:55` | C | **Fixed.** The first read showed one bare `ProgressView()` in the bottom section (shared with `.saving`) above an otherwise empty form (P42). Now `.loading` with no snapshot yet shows `CYSkeleton(variant: .formSection, label: "objects.loading")` with `.listRowBackground(Color.clear)`; a re-read with a snapshot on screen and `.saving` keep the labelled inline spinner (busy, P10). MP sections, copy and actions unchanged. |

Compile check: `CYSkeleton(variant:label:)` matches `App/DesignSystem/CYSkeleton.swift:27` (same call as `ClubOpsEventView.swift:51`); `flow.snapshot` and `flow.phase == …` are already used in this body; plain `if / else if` inside the existing `Section`. No `//` before a closing brace. (`tools/current_ci_manifest.json` hashes this file; not re-pinned, per the 03:45 rule.)

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Batch 14 A half (#460) done; #420 F21 swap is the B half (waits for `CYSignInRequiredState` in combined); still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 96 (11-29, half-hourly run): earnings analysis pre-read frame

Rebased on `origin/mp/r3-mine` (tip `fd8f82576`, continue 95) and merged `origin/ui/combined-r7` (clean; K60 home/onboarding contract tests, nothing in the Me area). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `6525f9095` (batch 14): #460 closed (continue 95); #420 F21 swap stays with the B half (B's last run, 15:52, came before batch 14; `CYSignInRequiredState` is now in combined, so B can take it). Re-scan: every `page spinner` hit in Me-area files (`check_design_consistency.py --list`) was checked. `ProfileFollowListView:77`, `MemberTemplateDetailView:38`, `TicketWalletTeamView:201`, `WalletCommerceViews:597`, `ProfileComplaintPreparationView:113`, `MemberReportProgressDetailView:118`, `AccountComplianceViews:300` and `MemberScoreAppealDetailView:42` are re-reads above content already on screen (P10 inline busy), so no change. One real first-load hit:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `subpackageMember` earnings-overview → 收入分析 (Me → 我的资产 → analysis) | `App/WalletIncomeAnalysisView.swift:50` | C | **Fixed.** Before the first read starts (no slice, not yet `.loading`), the page showed a bare `CYLoadingState()` spinner that then swapped to the `merchantMetric` skeleton (P42: one skeleton, no spinner→skeleton swap). That frame now draws the same labelled skeleton section (`wallet.loading`, id `wallet.analysis.loading`). Both skeleton sections now also carry `.listRowBackground(Color.clear)` (03:45 loading rule). |

Compile check: same `Section { CYSkeleton(variant:label:) }.accessibilityIdentifier(...)` shape as the `.loading` branch 15 lines above; `else { … }` block replaces a one-line `else`. No `//` before a closing brace. `Tests/ContractChecks/test_assetcenter_analysis_page_ready.py` and `test_wallet_income_analysis_closure.py` pass (14 tests). (`tools/current_ci_manifest.json` hashes this file; not re-pinned, per the 03:45 rule.)

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 97 (11-29, hourly run): k60-states batch 15 #477 (participation detail first-load skeleton)

Rebased on `origin/mp/r3-mine` (tip `290255809`, continue 96); merged `origin/ui/combined-r7` (`8496c3abb`) and `origin/mp/r3-mine-b` (`c8757739c`, run 28: **#420 host-tips F21 swap done (B lane)**). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 15 (`989fe06ef`, F22 first-List-row loader gate) hands one row `→ mine`: #477 (A half; a one-row list splits to A).

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #477 参与详情 | MP `subpackageMember/mycanyuinfo` (Me → 我的参与 → detail, pushed) | `App/PlayerJourneyViews.swift` `ParticipationDetail…` body | B | **Fixed.** The first read put one bare `ProgressView("playerJourney.parity.detailLoading")` as the only List row (F22 / P42). Now, while loading with no detail yet, the List shows `CYSkeleton(variant: .detail, label: "playerJourney.parity.detailLoading")` with `.listRowBackground(Color.clear)` (id `participation.detail.loading`); a re-read with the detail on screen keeps the labelled inline spinner (P10 busy). MP sections, order, issue/retry/sign-in paths unchanged. |

Compile check: `CYSkeleton(variant: .detail, label:)` is the same call as `ActivityDetailView.swift:380`; `loading` and `detail` are existing `@State`; plain `if / else if` inside the `List`.  The re-read spinner carries id `participation.detail.refreshing` (it is a refresh over content on screen, which the F22 gate exempts). No `//` before a closing brace. `test_w2_04_participation` (still pins the re-read spinner label), `test_w2_04_p2_orders_participation`, `test_profile_participation_schedule`, `test_pkg01_play_entry_closure`, `test_native_presentation_reuse`, `test_player_release_gate`: OK. (`tools/current_ci_manifest.json` hashes this file; not re-pinned, per the 03:45 rule.)

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Batch 15 `→ mine` (#477) done; #420 done by the B lane. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 98 (11-29, half-hourly run): Settings post governance paging row

Rebased on `origin/mp/r3-mine` (tip `ea4c0ae9b`, continue 97) and merged `origin/ui/combined-r7` (clean, 74 files; nothing in the Me area). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `989fe06ef` (batch 15; every `→ mine` row #188–#477 has a row here or in `mp-mine-b-r3.md`). The remaining Me-area `page spinner` hits are re-reads over content (P10) or merchant (`RewardPledgeViews:1366`): `ParticipantFormView:555` is the read-back after an outcome section already on screen, `ProfileSelfOrdersSection:60` is the reload under the #274 skeleton. So this run takes the Me-area `manual paging` hits (ADA 11-28 §3).

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `pages/shezhi/components/post-governance` (Settings → 帖文处置与申诉, sheet) | `App/SettingsPostGovernanceView.swift` | C | **Fixed.** The next page was a plain `Button("mpd.postGov.more")` that hid itself on tap (no busy text). MP `pg-more` reads 加载更多 / 加载中… and guards one read at a time (`loadMore()` checks `loadingMore`). Now `CYLoadMoreRow("mpd.postGov.more", isLoading: loadingMore)` (id `settings.postGov.more` unchanged): it loads when it scrolls in, keeps the button for VoiceOver, shows the busy label while the page reads, and `loadMore()` ignores a second call while one is running. Rows, failure notice (更多处置记录暂未取回) and appeal flow unchanged. |
| `AccountCollectionFavoritesView:147,369` (收藏 topics / posts load more) | — | — | **Not done.** `AccountCollectionFlowTests`, `AccountSavedPostCollectionFlowTests` and `FavoritesEndOfListFlowTests` reveal the load-more button and then tap it; an auto-loading row would load and vanish before the tap. Needs those UI tests rewritten to wait for the next page's row instead. |

Compile check: `CYLoadMoreRow(_:isLoading:action:)` matches `App/DesignSystem/CYLoadMoreRow.swift:12` (same call as `NativeChannelMentionEntry.swift:31`); the new `@State private var loadingMore` and the `loadMore()` method sit beside `pages` / `reload()` in the `@MainActor` sheet struct; `Task { await reload(); loadingMore = false }` is the existing `Task { await reload() }` shape. No `//` before a closing brace. No test reads `settings.postGov.more`.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS (manual paging 18 → 17). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`), the 收藏 load-more rows (UI tests tap the button). **Half done.**

## Continue 99 (11-29, hourly run): score appeal detail first-read skeleton

Rebased on `origin/mp/r3-mine` (tip `157c9bdfa`, continue 98); merged `origin/ui/combined-r7` (`9e51ea661`, clean) and `origin/mp/r3-mine-b` (`ae664f38e`, run 29: **收藏 topics / posts load-more → `CYLoadMoreRow`, UI tests scroll instead of tapping — done (B lane)**, closes the continue 98 Not done row). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 16 (`a6bb80a04`) hands no `→ mine` row and lists every earlier mine row closed (#420, #460, #477 re-checked).

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `subpackageMember` score appeal → 申诉详情 (Me → 积分申诉 → detail, pushed) | `App/MemberScoreAppealDetailView.swift:41` | C | **Fixed.** The first detail read (status chip, resolution note, score not on screen yet) showed a bare `ProgressView` row under the summary (P42). Now `flow.busy && flow.detail == nil` → `CYSkeleton(variant: .row, labelText: Text("score.detail.loading", tableName: "MemberScoreAppealList"))`, id `score.detail.loading`, clear row background; a pull-to-refresh over a loaded detail keeps the inline spinner (P10). Same words, same table. |

Compile check: `CYSkeleton(variant:labelText:)` matches `App/DesignSystem/CYSkeleton.swift:33`; `flow.detail` is `MemberScoreAppealDetail?` and `flow.busy` is `Bool` (`Core/MemberScoreAppealReadCoordinator.swift:36,42`); plain `if / else if` inside the existing `if let flow` block. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Every k60 `→ mine` row closed; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 100 (11-29, half-hourly run): 收藏 detail pushes pre-read frame

Rebased on `origin/mp/r3-mine` (tip `70cc51afe`, continue 99); merged `origin/ui/combined-r7` (`124d6de5b`, clean, 80 files; nothing in the Me area). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `a6bb80a04` (batch 16, no `→ mine` row). Next pages in the area without a row:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP 收藏 → saved post detail (Me → 收藏 → 帖子 → detail, pushed) | `App/ProfileFavoriteDetailDestination.swift:86` | C | **Fixed.** Before the account-owned reader exists the pushed page showed one centred bare `ProgressView("square.loading")` (P42). Now `CYSkeleton(variant: .detail, label: "square.loading")` top-aligned with the page gutter, the same frame as `SearchMapDetailViews.swift:23`; VoiceOver still reads 加载中…. |
| MP 收藏 → saved topic detail (Me → 收藏 → 话题 → detail, pushed) | `App/ProfileFavoriteTopicDestination.swift:79` | C | **Fixed.** Same change with `topic.loading`. |
| 收藏 remove sheet (`ProfileFavoriteRemovalView:239`), avatar / cover pickers (`ProfileAvatarDraftSection:184`, `ProfileLocalCoverSection:193`) | — | — | No change: these spinners are in-place action status inside a form row after a tap (P42 exempts busy rows). |

Compile check: `CYSkeleton(variant:label:)` with a `LocalizedStringKey` literal matches `App/DesignSystem/CYSkeleton.swift:27`; same modifier chain as `SearchMapDetailViews.swift:23`. `test_account_collection_structure.py` pins (`if let reader, selection.isCurrent`, `SquareDetailView(…)`, `SessionTopicDetailView(…)`) unchanged.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 101 (11-29, hourly run): withdrawal support money + 未到账 states

Merged `origin/ui/combined-r7` (receipt-only conflicts in other lanes' receipts, took combined) and `origin/mp/r3-mine-b` (`2082f06e5`, run 30, no new input). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `a6bb80a04` (batch 16, no `→ mine` row). Next page in the area without a row:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `subpackageA/pages/assetcenter/earnings` → 提现 support landing (Me → 我的资产 → 提现, pushed) | `App/WithdrawalSupportLandingView.swift` | C | **Fixed.** (1) Balance card and 未到账 rows printed the raw decimal and ISO code ("12.5 CNY"); 20:25 sweep rule is ¥12.50. `amount(_:currency:)` now uses `WalletNumberLocalization.money` + `WalletFormatting.symbolMoney` (same as the wallet asset rows), falling back to the code suffix for a currency without a glyph. (2) While the first read ran, 未到账 showed the "unavailable" line as if it had failed (P42); now `CYSkeleton(variant: .row, label: "wallet.loading")` with a clear row background. (3) Loaded with nothing pending, the section was a header with no rows (01:30 sweep pattern); now "暂无待结算资金 / No funds waiting to settle" (existing `WalletEarningsOverview` key). (4) Complaint-period dates were raw `2026-12-01`; now `WalletCivilDateLocalization.text` like `WalletEarningsOverview`. MP sections unchanged (balance → 未到账 → apply → contact → history). |

Compile check: `WalletFormatting(locale:)`, `.symbolMoney(_:currency:) -> String?`, `.amount(_:currency:)` (`App/WalletNumberLocalization.swift:37-55`); `WalletCivilDateLocalization.text(_:locale:)` (`App/WalletCivilDateLocalization.swift:6`); `CYSkeleton(variant:label:)` (`App/DesignSystem/CYSkeleton.swift:27`); `Text(_:tableName:)` same call as `WalletEarningsOverview.swift:97`. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 102 (11-29, half-hourly run): k60 batch 17 #556 ticket-entry dead end

Rebased on `origin/mp/r3-mine` (tip `75d8c807f`, continue 101); merged `origin/ui/combined-r7` (86 commits; only other lanes' receipts conflicted, took combined). `origin/mp/r3-mine-b` has nothing new. Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 17 (`f11786d0d`) hands one row `→ mine` (#556).

| Page | Native file | Level | Result |
|---|---|---|---|
| MP 我的订单 → order ticket entry (Me → 我的订单 → 查看票券, pushed), k60 #556 | `App/OwnedOrderComposition.swift:190` (`ProfileOrderTicketUnavailableView`, also used by `ProfileOrdersView.swift:580`) | C | **Fixed (F11).** The unconfigured-reader state was a bare `ContentUnavailableView` with no action on a pushed page (dead end). Now `RouteUnavailableState(identifier: "orderTicketEntry.changed", title: Text("orderTicketEntry.unavailable"))`: same title words, adds 返回 / Back when pushed or presented; identifier kept so `cb99-accessibility-ids` still matches. |

Compile check: `RouteUnavailableState(identifier:title:)` matches `App/MemberMissingLinkState.swift:25-30`, same call as `IMVoiceViews.swift:34`. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Batch 17 `→ mine` (#556) done; still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 103 (11-29, hourly run): wallet ledger signed-out dead end

Merged `origin/ui/combined-r7` (`acc8cbab0`; only other lanes' receipts conflicted, took combined) and `origin/mp/r3-mine-b` (`d9d8f6332`, run 31, receipt only). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 18 (`74131556b`) hands no `→ mine` row (#556 done in continue 102). Following its note (grep shared `*Issue` views that map `.unauthorized` to text with no sign-in), the Me-area hit:

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `subpackageA/pages/assetcenter` 收益 / 收入明细 / 资金 / 积分明细 (Me → 我的资产 → ledgers, pushed) | `App/WalletCommerceViews.swift:96` (`WalletIssueView`, call sites `:186`, `:439`, `:588`) | C | **Fixed (F21 pattern).** Signed out or session expired showed 登录后可查看 (or the page's `loginKey`) with a lock and **no action**: a dead end on a pushed page. Now one `.borderedProminent` 登录 / Sign in (`mp.common.signIn`, id `wallet.signIn`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)`, same as `MemberTemplateDetailView:48`; with neither host action the state stays without a button (no dead button). Retry / unavailable states and all copy unchanged. |

Compile check: `RootSignInAction.signedOutAction(fallback:) -> (() -> Void)?` (`App/RootSignInEnvironment.swift:17`); `\.rootSignIn` / `\.rootTabSwitch` environment keys as in `MemberTemplateDetailView.swift:30-31`; `if … else if needsSignIn, let signIn = …` inside the `CYStateActions` `@ViewBuilder` closure. No `//` before a closing brace. No test reads `WalletIssueView`'s body.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 104 (11-29, half-hourly run): scan only, no new Me-area defect

Rebased on `origin/mp/r3-mine` (tip `b95ce8baf`, continue 103); merged `origin/ui/combined-r7` (`5ff89a510`, clean). `origin/mp/r3-mine-b` has nothing new (`d9d8f6332`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8 (re-checked `zh-Hans-e4-member.jpg`: no issue). `k60-states-r3.md` tip still `74131556b` (batch 18, no `→ mine` row). Every `pages/member` / `subpackageMember` page (57 dirs in `origin/mp-source`) already has a row in the A or B receipt.

Scans this run (OWNER GOAL P0 order), none left a Me-area defect:
- Signed-out dead ends (`.unauthorized` / `signedOut` in Me files without a sign-in action): `SettingsView:78` row already opens sign-in (B-SZ-04); `ProfileSettingsProfileEntry` (`ProfileSettingsProfileRoute.swift:80`) has no caller; `WalletIncomeAnalysisView:25` has 登录; `WalletFundsStagesInline` signed-out line sits inside the page whose `WalletIssueView` got 登录 in continue 103.
- First-load spinners (P42): `AccountComplianceViews`, `MemberReportProgressDetailView`, `MemberScoreAppealDetailView`, `ProfileComplaintPreparationView`, `ProfileFollowListView`, `SocialInviteHistoryView`, `ProfileSelfOrdersSection` all use `CYSkeleton` first and keep the inline spinner only for re-reads (P10).
- Empty-action buttons: `OrderPassPreviewView:60` / `OrderLifecycleView:421` are disabled hard-off labels (purchase/verification off), `MemberHomeFixture` alert is `#if DEBUG` only.

Out of area, not touched: `NativeBlacklistView` `.closed` state (friends, under `NativeFriendHomeView`). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 105 (11-29, hourly run): Me identity card city placeholder

Merged `origin/ui/combined-r7` (`15b76d486`, clean) onto `origin/mp/r3-mine` (`5c869e2b3`). `origin/mp/r3-mine-b` has nothing new (`9995d14ac`, run 32, receipt only). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `74131556b` (batch 18, no `→ mine` row). Scan this run: `"—"` placeholders shown as data in Me-area files (18:15 sweep rule "placeholders shown as data").

| Page | Native file | Level | Result |
|---|---|---|---|
| MP `pages/member/index` → identity card city (`subpackageMember/components/cy/profile/index.wxml:74`) | `App/MemberHomeHeader.swift:82` | A | **Fixed.** A player with no city saw "📍 —" under the level line. MP shows the `pc-gamer-loc` row only `wx:if="{{cityName && cityName !== '—'}}"`. Native now hides the whole Label when the trimmed city is empty or "—" (`cityName: String?`), so no placeholder reads as data. |
| Other `"—"` hits in Me files (order amounts `ProfileOrdersView:494/843`, wallet hero, report stage, appeal session, Settings About) | — | — | No change: unknown money/IDs inside a labelled row with a spoken "unknown" label (MP OR-021 keeps the row); not a placeholder for a whole field. |

Compile check: `MemberIdentitySnapshot.city` is `String` (`Core/MemberHome.swift:37`); `if let cityName { … }` inside the existing `VStack`; no `//` before a closing brace. No test or contract reads `member.card.city`.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 106 (11-29, half-hourly run): support tickets signed-out dead end + empty action (k60 #619)

Rebased on `origin/mp/r3-mine` (`9515caa41`, continue 105 gates); merged `origin/ui/combined-r7` (`80f25aa02`; only `mp-roam-r3.md` / `mp-states-r3.md` receipts conflicted, took combined). `origin/mp/r3-mine-b` has nothing new (`9995d14ac`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 19 (`d17064009`) hands one row `→ mine` (#619). Split at run start (15:45 rule): one open row → A half.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 设置 → 我的客服工单 (support ticket read, pushed), k60 #619 | `App/SupportTicketReadView.swift:72-91` | C | **Fixed (F21).** Signed out, the page showed only "当前读取权限不可用或已变化，请返回后重新打开" with no action. Now, when no reader exists and `session.isSignedIn` is false, it shows `CYSignInRequiredState(identifier: "support.read.signIn")` (请先登录 + 登录 `.borderedProminent`); a signed-in player whose read access is off keeps the old text. The empty list's `ContentUnavailableView` now carries its one action 重新读取工单列表 (`actions:`), and the separate reload pill below hides while that empty state shows, so there is one action, not two (P41). Detail / list / error paths unchanged. |

Compile check: `CYSignInRequiredState(identifier:)` (`App/DesignSystem/CYSignInRequiredState.swift:8`, other params defaulted); `AppSession.isSignedIn` (`App/AppSession.swift:6706`); `ContentUnavailableView { } actions: { }` form as in `CYSignInRequiredState`; `rendered` / `resumeNumber` already in scope. No `//` before a closing brace. No test reads the view body (`SupportTicketR463HostTests` covers the session host only).
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 107 (11-29, hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `6d434a5a9`, continue 106); merged `origin/ui/combined-r7` (`a0ed12c5c`; only other lanes' receipts conflicted, took combined; no Me-area file changed). `origin/mp/r3-mine-b` has nothing new (run 33, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 20 (`8d6e1a18e`) hands no new `→ mine` row; it still lists #619 open because it checked combined before continue 106 merged (fixed here: `SupportTicketsView` signed-out 登录 + empty reload). Batch 21 queue names four Me files, checked ahead: `ProfileSettingsProfileRoute` (no caller), `ProfileSettingsFavoritesRoute:171` and `ProfileSelfEditAccess:34` ("changed" states already carry 关闭, not dead ends), `ProfileContactQREditor:55` (MP 未添加 empty, pinned by `test_profile_contact_qr_removal.py`). Re-scan: every Me-area page loader with a `ProgressView` is the P10 re-read row behind a first-read `CYSkeleton`; every `subpackageMember/*` page in `docs/mp-pages/` (30) has a receipt row here or in the B receipt. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 108 (11-29, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `fb8a95f01`, continue 107); merged `origin/ui/combined-r7` (`92a6b3daf`; only `mp-states-r3.md` conflicted, took combined; the one Me-area file changed upstream, `WalletCommerceViews.swift`, is an a11y-dt VoiceOver row merge, no conflict). `origin/mp/r3-mine-b` has nothing new (`87ef477dd`, run 33, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `8d6e1a18e` (batch 20, no new `→ mine` row). Re-scan of `App/Member*` / `Profile*` / `Wallet*` / `Settings*` / `SupportTicket*` (101 files): no `.font(.system(size:))`, `.tracking`, `.kerning`, `Color(red:)` or forced colour scheme; every `try!` / `fatalError` is in a `*Fixture*` file or an unavailable `init(coder:)`. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change. **Half done.**

## Continue 109 (11-29, hourly run): location-share unavailable dead end (k60 #667)

Rebased on `origin/mp/r3-mine` (tip `2efd9a1f0`, continue 108); merged `origin/ui/combined-r7` (`1748c70aa`; only other lanes' receipts conflicted, took combined). `origin/mp/r3-mine-b` has nothing new (`098950609`, run 34, half done). Brief tip still `fceaa6afd`; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 21 (`cf5666d2a`) hands two rows `→ mine`: #667 (F11 dead end) and #688 (copy-only). Split at run start (15:45 rule): A takes #667, B takes #688.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 设置 → 位置共享 / public profile → 共享位置 (pushed), unavailable state, k60 #667 | `App/PersonalLocationShareHost.swift:332-349` | C | **Fixed (F11).** When the location-share host or coordinator is missing, the pushed page showed a bare `ContentUnavailableView` (title + reason) with no action. It now uses the shared `CYStateLayout` (same as `RouteUnavailableState`) with the page's own tabled title and reason plus 返回 / Back (`personalLocationShare.unavailable.back`) when pushed or presented; nav title 位置共享管理 kept inline. The `Text("personalLocationShare.unavailable.*", tableName: "PersonalLocationShare")` keys stay in the struct, so `personal_location_share_source_contracts.py` still sees them. |

Compile check: `CYStateLayout(kind:title:detail:primary:primaryIdentifier:)` (`App/DesignSystem/CYStateKit.swift:125`), same call shape as `RouteUnavailableState` (`App/MemberMissingLinkState.swift:33`); `\.dismiss` / `\.isPresented` environment; no `//` before a closing brace. #688 (`MyProjectMutationViews` 已完成 catalog key) is the B half.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. `test_personal_location_share_checker_parser.py` has 1 failure that is pre-existing on the base (`personalLocationShare.loadingEligibility` missing from the rendered set; unrelated to this change, both `unavailable.*` keys still rendered). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 110 (11-29, half-hourly run): compliance unknown state read three times by VoiceOver

Rebased on `origin/mp/r3-mine` (tip `7735dfa3c`, continue 109); merged `origin/ui/combined-r7` (`f8864fbf2`; only `mp-roam-r3.md` / `mp-states-r3.md` conflicted, took combined; Me-area files changed upstream are a11y-dt chevron `accessibilityHidden` lines in Settings / Account, no conflict). `origin/mp/r3-mine-b` has nothing new (`098950609`, run 34). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `cf5666d2a` (batch 21): #667 fixed in continue 109; #688 (`MyProjectMutationViews` 已完成 chip, label = value = hint) stays the B half. Re-scan this run: Me-area views whose `accessibilityHint` repeats the `accessibilityLabel`.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 设置 → 注销账号 (account compliance), unknown result state | `App/AccountComplianceViews.swift:665` | C | **Fixed (P0 a11y).** The unknown state set label 状态未知, value "—" and hint 状态未知 on the same `Text`, so VoiceOver read "状态未知, —, 状态未知". The overrides are removed; the `Text` reads itself once. Identifier `compliance.unknown` kept (Core tests pin the key in Core, not the view modifiers). |
| Same scan, other hits | `App/MyProjectMutationViews.swift:40/53/63` | — | Left for the B half (#688 is the same file). |

Compile check: only removed modifiers from a `Text` in a `switch` case; no `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 111 (11-30, hourly run): orient-score entry issue copy (k60 #705)

Rebased on `origin/mp/r3-mine` (tip `f60fabae9`, continue 110); merged `origin/ui/combined-r7` (`02224f2da`; only other lanes' receipts conflicted, took combined) and `origin/mp/r3-mine-b` (run 35: #688 fixed, so the `MyProjectMutationViews` hand-off from continue 110 is closed **(B lane)**). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 22 (`f91d671c1`) closes #667 and hands one new row `→ mine`: #705 (copy-only). Split at run start (15:45 rule): one open row → A half.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 参与详情 (`subpackageMember` mycanyuinfo) → 定向成绩 entry, unavailable state, k60 #705 | `App/OrphanScreenMounts.swift:95-103`; `Resources/OrphanMounts.xcstrings` | C | **Fixed.** The MP cy-error line and its retry used inline `CoreLoopCopy.t(zh, en)`: now table keys `orphanMount.orientScore.entry.issue` (角色卡与成绩入口暂不可用 / Character card and score are unavailable right now) and `orphanMount.orientScore.entry.retry` (重新加载 / Reload) in the same `OrphanMounts` table as the entry title, same words. The now-unused `locale` environment property is removed. Identifiers `playerJourney.orientScore.entry.issue/retry` unchanged; no test or contract pins the old literals. |

Compile check: `Text(_ key: LocalizedStringKey, tableName:)` is the same form as the entry label two lines below (`Text("orphanMount.orientScore.entry", tableName: "OrphanMounts")`); `locale` had no other use in the struct; no `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 112 (11-30, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `0ccafaaf1`, continue 111); merged `origin/ui/combined-r7` (`832872ef5`; only `mp-roam-r3.md` / `mp-states-r3.md` conflicted, took combined; no Me-area Swift file changed upstream). `origin/mp/r3-mine-b` has nothing new (`7e1b12cc0`, run 35). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `f91d671c1` (batch 22): #705 fixed in continue 111, no other open `→ mine` row. Re-scan this run (Member* / Account* / Wallet* / MyProject* / Settings*): accessibility hint equal to label (0 hits), `.font(.system(size:))` / `.tracking` / `.kerning` (0 hits), `ContentUnavailableView` error states without an action: `MemberTemplateDetailView:68` has 重试 below it, the others are list empty states (no action in the MP either). `MemberIdentityAvatarView:160` literal `用户头像` is a catalog key with en "User avatar". No code change.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 113 (11-30, hourly run): content landing signed-out dead end (k60 #730)

Rebased on `origin/mp/r3-mine` (tip `900e47edd`, continue 112); merged `origin/ui/combined-r7` (`c1a3890ab`; only `mp-states-r3.md` conflicted, took combined). `origin/mp/r3-mine-b` has nothing new (`934f1d4c4`, run 36, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. New input: `k60-states-r3.md` batch 23 (`4e35664e0`) hands one row `→ mine`: #730 (F21). Split at run start (15:45 rule): one open row → A half.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 账号 → 内容落地页 (content landing editor, pushed), signed-out state, k60 #730 | `App/ContentLandingScreen.swift:47` | C | **Fixed (F21).** Signed out, the page showed a text-only `CYEmptyState` 登录后编辑落地页 with no action. It now uses `CYSignInRequiredState(identifier: "contentLanding.signedOut", title: Text("contentLanding.signedOut"))`: same words, plus the one 登录 `.borderedProminent` action that opens the root sign-in sheet over the page. Empty / loading / error (重试) / ready unchanged. |

Compile check: `CYSignInRequiredState(identifier:title:)` (`App/DesignSystem/CYSignInRequiredState.swift:8`, other params defaulted), same one-liner the k60 row names; key `contentLanding.signedOut` is in `Resources/Localizable.xcstrings` (en "Sign in to edit the landing page"); no test or contract reads the old view. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 114 (11-30, half-hourly run): Me card greeting read debug values to VoiceOver

Rebased on `origin/mp/r3-mine` (tip `b83725cb5`, continue 113); merged `origin/ui/combined-r7` (`b2f1a983e`; only `mp-roam-r3.md` / `mp-states-r3.md` conflicted, took combined; no Me-area Swift change upstream). `origin/mp/r3-mine-b` has nothing new (`934f1d4c4`, run 36). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `4e35664e0` (batch 23): #730 fixed in continue 113, no other open `→ mine` row. Re-scan this run (Member* / Account* / Wallet* / MyProject* / Settings*): Chinese UI literals without an en catalog entry (0), empty button actions (only alert cancels), `Text(verbatim:)` literals.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me (`pages/member` profile card), greeting line | `App/MemberHomeHeader.swift:67` | C | **Fixed (P0 a11y).** The greeting `Text` carried `.accessibilityValue("\(role) userType:… clubLeader:…")`, a contract readback string, so VoiceOver read e.g. "早上好, player userType:1 clubLeader:false". The modifier is removed; the line reads only the greeting. Identifier `member.card.greeting` kept; no test or tool reads that value. |
| Same scan, other hit | `App/MemberSubscriptionAndOrderInvoiceSectionView.swift:143` | — | English engineering header ("w2-03 …"), but the view is not mounted anywhere in `App/` (0 references), so a player can't reach it. Left as is. |

Compile check: one modifier line removed from a modifier chain; the chain still ends in `.accessibilityIdentifier(...)` inside the `if let`. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 115 (11-30, hourly run): creator center signed-out dead end (k60 #758)

Rebased on `origin/mp/r3-mine` (tip `5cdab27ce`, continue 114); merged `origin/ui/combined-r7` (only `mp-states-r3.md` conflicted, took combined). `origin/mp/r3-mine-b` has nothing new (`2de9f82f6`, run 37). Brief tip still `fceaa6afd`; latest sweep still build 8b103a0d8. New input: `origin/mp/r3-k60-states` batch 24 (`1d2716694`) hands two rows `→ mine`: #758 (signed-out dead end) and #780 (copy-only, order after-sale sections). Split at run start (15:45 rule): A takes #758, B takes #780.

| Page | Native file | Level | Result |
|---|---|---|---|
| 创作中心 Creator content center (Me → 创作中心), signed-out state | `App/CreatorContentViews.swift` (`CreatorContentCenterView.issue`) | C | **Fixed (P0 dead end, k60 #758).** `issue(.login)` built `CreatorContentIssueView` without `onLogin`, so a signed-out player saw only the reason text (retry is hidden for `.login`) with no way forward. The center now reads `rootTabSwitch` / `rootSignIn` from the environment and passes `onLogin: rootSignIn.signedOutAction(fallback: rootTabSwitch)`, the same action 我的项目 already uses (`:206`): `.borderedProminent` 登录 (`projects.signInAction`). |

Compile check: two `@Environment` lines added beside the existing `scenePhase`; the helper keeps its `some View` return with one expression. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 116 (11-30, half-hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `87c01ed4a`, continue 115); merged `origin/ui/combined-r7` (`ba5249920`; only `mp-states-r3.md` conflicted, took combined; the one Me-area Swift change upstream, `MemberScoreAppealDetailView.swift:24` `.tertiary` → `.secondary`, is a contrast fix from another lane, no conflict). `origin/mp/r3-mine-b` has nothing new (`2de9f82f6`, run 37). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `1d2716694` (batch 24; #758 done in continue 115, #780 is the B half). Re-scan of the 113 `App/Member*` / `Profile*` / `Wallet*` / `Settings*` / `Points*` / `Ticket*` files: no signed-out `CYEmptyState` / `ContentUnavailableView` without an action; no `accessibilityValue` carrying debug or contract strings in a Release path (`ProfileFavoriteRemovalView.swift:34` lifecycle evidence is `#if DEBUG` + launch-argument gated; the other `Text(verbatim:)` English hits are in `*Fixture*` files). Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). No code change, so gates not re-run. **Half done.**

## Continue 117 (11-30, hourly run): no new input, A half done

Rebased on `origin/mp/r3-mine` (tip `afb2c712c`, continue 116); merged `origin/ui/combined-r7` (`fbdc2f827`; only `mp-roam-r3.md` / `mp-states-r3.md` conflicted, took combined) and `origin/mp/r3-mine-b` (`55d43e6f2`, run 38: #780 order after-sale copy → catalog keys, **done (B lane)**; `Localizable.xcstrings` append conflict resolved by key union, 24 B keys added, no key dropped). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` batch 25 (`88fd3fa5f`) hands no `→ mine` row (#821 support-and-safety legal copy is owner FP-O7; #822 invoice entry ✓). Upstream Me-area changes checked: `TicketPassPresentView` copy moved to `ticketWallet.present.*` keys (all 5 have en + zh-Hans), `MemberTemplateDetailView:58` failure state is now one `CYEmptyState` with 重试 (no retry when not configured), matching the MP cy-error. No code change. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 118 (11-30, half-hourly run): 已完成 history first-load skeleton

Rebased on `origin/mp/r3-mine` (tip `1a459c552`, continue 117); merged `origin/ui/combined-r7` (`e9eee045a`; `mp-roam-r3.md` / `mp-states-r3.md` took combined; `Localizable.xcstrings` append conflict resolved by key union, 3 `homeToday.meetingPoint.*` keys added, none dropped; no Me-area Swift change upstream). `origin/mp/r3-mine-b` has nothing new (`55d43e6f2`, run 38). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `88fd3fa5f` (batch 25, no `→ mine` row). Every `subpackageMember` page has a receipt row; the only `subpackageMember` wxml without one are shared components (`components/cy/*`), and `scene-member-participation-detail` is covered under `mycanyuinfo`. Re-scan this run: first-load states that are a lone spinner (P42).

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 我的参与 → 已完成 (completed play history), first load | `App/PlayerJourneyViews.swift:693` (`CompletedPlayHistoryView`) | B | **Fixed (P42).** The first read showed one bare `ProgressView("playerJourney.loading")` as the only List row, while 我的参与 itself (`:316`) and 参与详情 (#477) already show skeleton rows. Now `CYSkeleton(variant: .row, label: "playerJourney.loading")` with `.listRowBackground(Color.clear)`, id `playerJourney.completed.loading`; VoiceOver label unchanged (key has en + zh-Hans). Signed-out, empty, issue/retry and refresh paths unchanged. |

Compile check: `CYSkeleton(variant:label:)` (`App/DesignSystem/CYSkeleton.swift:27`), same call as `ClubStoryHostAnswer.swift:62`; the `else if` branch keeps one view-builder block. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 119 (11-30, hourly run): own-profile Archetype row showed "—" as data

Branch reset to `origin/mp/r3-mine` (tip `f939a8e78`, continue 118); merged `origin/ui/combined-r7` (`9c68ef743`; only other lanes' receipts conflicted, took combined; no Me-area Swift change upstream). `origin/mp/r3-mine-b` has nothing new (`df2b4b70d`, run 39, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` batch 26 (`033a7cb98`) hands no `→ mine` row. Re-scan this run: `"—"` placeholders rendered as data in Me-area files (18:15 sweep rule).

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 公开主页 (own) → 六维 Attributes section, 原型 row | `App/MemberAttributesSection.swift:20-33` | B | **Fixed (P-states).** With no archetype assigned yet, the row read "原型 —" / "Archetype —" (spoken "未知"). Now the row is hidden until the server sends an archetype (`archetypeName(_:chinese:)` also drops a label whose display falls back to "—"); title, six attributes, titles rows, skeleton, empty and issue paths unchanged. No test or contract pins the removed text. |

Other `"—"` hits checked and left: order amounts / balance / counts already speak "未知" via `topic.countUnknown` (a11y-dt r3) and stand in table cells where hiding would shift columns; `MemberHomeHeader` 积分 "—" is the documented unknown-before-read state.
Compile check: `CityMonopolyLabel.display(chinese:)` (`Core/CityMonopolyContracts.swift:88`, public, non-throwing); static func on a `@MainActor` struct called from `body`; no `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 120 (11-30, half-hourly run): Settings row icon tiles at AX sizes

Branch reset to `origin/mp/r3-mine` (tip `2b4d6639f`, continue 119); merged `origin/ui/combined-r7` (`04ed58d12`; only other lanes' receipts conflicted, took combined; upstream Me-area changes are a11y-dt run 111 spoken "未知" for `PassportView` counts and the deregistration time row, no conflict). `origin/mp/r3-mine-b` has nothing new (`df2b4b70d`, run 39). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `033a7cb98` (batch 26, no `→ mine` row). Re-scan this run (112 Me-area files): raw `yyyy-MM-dd` dates shown to players (0: 申诉 list, invite timeline, ticket wallet and ledgers all go through locale formatters), pushed pages with a large title (0), lone first-load spinners (0 new), fixed frames around scaling text.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 设置 (every row with an icon tile: account, privacy, support, about) | `App/SettingsSupportSections.swift:212` (`SettingsTileLabelStyle`) | C | **Fixed (P0 layout at AX sizes).** The tile was a fixed 30×30 pt square around a `.body` glyph that grows with Dynamic Type, so at AX3–AX5 the white glyph spilled out of the tinted square. The side is now `@ScaledMetric(relativeTo: .body)` (30 pt at the default size, unchanged look), so glyph and tile grow together like the Settings app. Tint, radius, title and row identifiers unchanged. |

Compile check: `@ScaledMetric(relativeTo: .body) private var … : CGFloat = 30` is the pattern in `AccountCollectionFavoritesView.swift:87`; a `LabelStyle` struct may hold `@ScaledMetric` like `@Environment`. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 121 (11-30, hourly run): "page changed" fallbacks on pushed Me pages had no Back

Branch reset to `origin/mp/r3-mine` (tip `f2711d3df`, continue 120); merged `origin/ui/combined-r7` (`f7a25b543`; only other lanes' receipts conflicted, took combined). `origin/mp/r3-mine-b` has nothing new (`bb1650e29`, run 40, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` batch 27 (`1500e9d04`) hands no `→ mine` row (#867 publish, #866 journey, #887 activity). Re-scan this run: Me-area Chinese literals outside the catalog (none untranslated: every hit is `copy(zh, en)` / `MemberPopupCopy.text` / search keywords), empty actions (none live), and the k60 H1 pattern (bare "changed" sentence on a pushed page).

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 项目 tab → 我的项目 / project detail, when the account or context changed after the push | `App/ProfileSelfProjectsSection.swift:150,163` | C | **Fixed (P0 dead end, k60 H1).** The pushed page showed only the bare sentence "This page changed. Go back and open it again." with no action. Now `RouteUnavailableState` with the same `social.changed` words and 返回 / Back (`profile.selfProjects.changed`, `profile.selfProjects.project.changed`). |
| Me → 项目 tab → 我的订单 / order detail, same case | `App/ProfileSelfOrdersSection.swift:140,150` | C | **Fixed (same).** `profile.selfOrders.changed`, `profile.selfOrders.order.changed`. |
| Me → 推文 tab → post detail, same case | `App/ProfileAuthorPostsSection.swift:70` | B | **Fixed (same).** `profile.postsRefresh.post.changed`. The in-list row at `:23` (a `Section` row, not a page) stays a sentence. |

Compile check: `RouteUnavailableState(identifier:title:)` (`App/MemberMissingLinkState.swift:25`, `title: Text`), same call as `ProfileFollowListView.swift:136`; each site is one branch of an `if/else` in a `body` or `NavigationLink` destination builder. No test or contract pins the removed bare text (`social.changed` appears only in `tools/add_social_localizations.py`, key unchanged). No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**

## Continue 122 (11-30, half-hourly run): support tickets showed raw server codes and engineering zh copy

Branch reset to `origin/mp/r3-mine` (tip `4199c426c`, continue 121); merged `origin/ui/combined-r7` (`f2dec317e`; only `mp-nav-r3.md` / `mp-states-r3.md` conflicted, took combined; no Me-area Swift change upstream). `origin/mp/r3-mine-b` has nothing new (`bb1650e29`, run 40, half done). Brief tip still `fceaa6afd`: no new mp-mine coordinator row, no [mp-mine] Contract cleanup row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `1500e9d04` (batch 27, no `→ mine` row). Re-scan this run: pushed Me pages without an inline navigation title (OWNER RULE 2), then raw values on those pages.

| Page | Native file | Level | Result |
|---|---|---|---|
| Me → 设置 → 我的客服工单 (app-only row, no MP page) | `App/SupportTicketReadView.swift`, `Resources/SupportTicketRead.xcstrings` | C | **Fixed (P1 debug text visible + OWNER RULE 2).** (1) The pushed page had no navigation title, only a `CYHeroHeader` row in the form; now `.navigationTitle` 我的客服工单 / My support tickets, `.inline`, and the hero row is gone. (2) Server codes were shown as data: list row "T123 · PENDING_AGENT", status field, message sender "MEMBER", events "REPLY · SUPPORT" / "APPLIED", plus "· MEMBER #<own id>" on the reference, the event `request_id` UUID and "v3". Every code in the contract sets (`Core/SupportTicketReadContracts.swift:28,51,73,75`) now reads as words through `supportTicketReadEnum(group, raw)` (31 new keys, e.g. 待客服回复 / Waiting for support, 客服 / Support, 已完成 / Done); an unknown code still shows as sent. The own member id, request id and version lines are dropped. (3) zh copy that read like engineering notes ("本次读取未返回工单。", "原工单时区", "返回内容无法核实，未展示旧结果为新结果。") is rewritten to plain player Chinese matching the en lines (暂无工单, 时区, 工单加载异常，请重试。). Keys unchanged. |

Compile check: `supportTicketReadEnum` returns `Text` (both branches `Text`), so `.cyText(.meta)` uses the `Text` overload; the `HStack { … }.cyText(.meta)` uses the `View` overload (`CYDesignTokens.swift:399`). `LabeledContent { Text } label: { Text }` mirrors `field(_:_:)` in the same file. No test or contract pins the removed strings (`tools/current_ci_manifest.json` hash for this file was already stale). No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS (scope line), a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. Still blocked: `CharacterCardReadbackView` byte pin, `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`). **Half done.**
