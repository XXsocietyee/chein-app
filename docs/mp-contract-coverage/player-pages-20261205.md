# Chein App ↔ Mini-Program Player Pages: Parity Plan

2026-12-05. Live version: https://claude.ai/artifact/3hYFQTnJCMAEQwZfWqyScX

## Summary

Every player page exists in the app as a native screen; the distance to the mini-program is in what is inside them, and it is uneven.

| Family | How close | Size of the work | Biggest gap |
| --- | --- | --- | --- |
| Clubs | Close | Small | Image uploads and host apply not switched on |
| Template pages and topic detail | Close | Small to medium | Route progress always shows 0 of 0 |
| Theme purchase | Screens exist, switched off | Medium | Checkout ignores the server quote; no 单人票 / 双人票 / 小队票 sheet; no 优惠码 |
| Promotional materials | About half | Medium to large | Shared links never open the app; share images carry no scannable code |
| Theme and gameplay editing | Furthest | Large | No chapter rewards, rations, backpack or branching |

Compared in code: mini-program `XXsocietyee/chengyin` master `db2bf407`; app `XXsocietyee/chein-app` `parity/g11-integrated` `9c14a6856`.

## All mini-program pages, counted

No player page is missing from the app. Full table: `player-pages.csv` in this folder (also on GitHub, branch `cloud/1205-briefs`, `docs/cloud-1205/player-pages.csv`).

| Player pages (131) | Count |
| --- | --- |
| Reachable native screen | 113 |
| Partial | 7 |
| Blocked by no-purchase or no-payout | 5 |
| Retired in the mini-program | 6 |
| Missing | 0 |

The other 37 pages are merchant or cooperation pages, all hidden in Release.

Partial pages: `publish/fabu` (large: 分支任务, 图片组, 已移到/撤销 bar, 待归章 materials, 录入地点, ticket time pickers), `publish/temp` (medium: 添加卡片, scene-image target placement), `roam` (medium: 演示点·仅浏览 pins, 足迹边缘, 去这儿), `play/index`, `free-explore`, `invoice-detail`, `subpackageRoam/session` (small).

"Reachable" is an upper bound, not "finished": the count checked routes and that labels exist in the app, not each screen section by section. 106 of the 113 list small gaps, and the deeper comparison below found real gaps on pages counted as reachable.

## Theme purchase

The player buys from the topic detail: hero button → 标准单人票 sheet → checkout → pass reveal. `pages/topic/pricing` is the author's 确认终价 page, not a player purchase.

| Mini-program | App today | What is missing |
| --- | --- | --- |
| Hero button states | Partial | Sticky bottom bar instead of the button on the hero; buy shows 暂未开售 in v1 |
| 标准单人票 sheet: 单人票 / 双人票 / 小队票, 合计 + 人均 | Missing | Seat products do not exist in the app |
| Checkout 确认订单 card | Partial | Generic form layout |
| 费用明细 from the server quote | Partial | App never calls `/api/registration/quote` |
| 本单 ¥0 when a pass covers the topic | Partial | Total still shows full price |
| 优惠码 | Missing | |
| 参与人信息 with phone binding | Partial | Two free text fields |
| Pay, 购买成功, pass reveal, seat-unlock steps | Partial, blocked | Seat-unlock only in pass market |
| Pass market, membership, orders | Same, blocked | Hidden in v1 |
| Gift claim and 兑换码 | Blocked | `claimsEnabled = false`, though not a purchase |

Size: medium. No endpoint is missing.

## Template pages and topic detail

| Mini-program | App today | What is missing |
| --- | --- | --- |
| 发布 tab template shelf | Partial | Tag does not open category page; topic shelves are a grid, not 3-row rails |
| Topic preview deck, 用这个模板 | Same | 用这个模板 shown only with the player-write grant |
| Topic / game template detail | Same | |
| Topic detail | Partial | No moving cover; 详情 shows a merchant count instead of 参与商家 cards |
| Route progress | Broken | Hard-coded 0 of 0 |
| Share card | Missing | Poster component exists, unused |
| 去加入俱乐部 gate in session picker | Missing | |
| Theme records → 本局结果 | Partial | No 已发现的结局 or exhibits |

Check three app-only leftovers: a dead 出发方式 popover, a points card promising 「路线票可抵扣减免」 while sales are off, a venue card removed on 10-29. Size: small to medium.

## Theme and gameplay editing

| Field or flow | App today |
| --- | --- |
| 归属俱乐部 selector | Partial: read-only |
| 章节奖励, 章末配给 / 章末消耗, 互斥选项, 背包, 途中彩蛋, 章节视频 | Missing |
| 完成要求 | Partial: 超出后补做一站 missing |
| Chapter 商家承接 | Missing (merchant-gated) |
| Node 玩法 | Partial |
| Shared template on a node: 仅为本站另存副本 / 修改原模板 | Missing — an edit can silently change other nodes |
| Per-plan 结局 / 主题资源 | Missing |
| Multiple photos | Partial |
| Barter, mixer, hidden-object hotspot authoring | Missing |
| Activity publish 已售出 lock | Not found |
| 删除章节, 删除节点, 退款规则 | Present |
| 商家招商 | Present and visible in v1 — owner check |

Size: large. Unknown fields are preserved on save (not round-trip tested).

## Clubs

All 21 club pages are native and most writes work in Release. Remaining: post-image, logo and cover uploads need the media receipt; 申请成为主理人 is not reachable from the player entry; 清退并退款 read-only by default; group code saves via the share sheet; club share is text only. Settlement and payouts are blocked by v1. Five recovery/receipt routes the app relies on are absent on the backend. Size: small.

## Promotional materials

About half done. Universal links are off (`QUESTIFY_ASSOCIATED_DOMAINS = NO`, no association file on `www.chengyinhub.com`), so shared links never open the app; share images carry WeChat codes an iPhone cannot scan; the referral token is gated on the payout switch and `inviter` / `ref` is never captured. Missing or partial: QR on roam share card, completion card on profile/topic/team/official pages, copy/share on 我的邀请链接, 邀请好友 player code, club cover card, recap share cards. Size: medium to large.

## Plan

1. Template and topic quick fixes (small, now): route progress, 用这个模板, theme records, 去加入俱乐部 gate, category page, rails, 参与商家 cards, remove three leftovers.
2. Gameplay editor completeness (large, now): chapter rules, club picker, photos, shared-template choice first, per-plan endings, barter/mixer/hotspot authoring. Accept with a round-trip test on a real draft.
3. Club finishing (small, now): uploads via media receipt, host-apply entry, save group code to Photos.
4. Sharing on iOS (medium–large, needs backend): association file + universal links, QR share card everywhere, 邀请好友, `inviter` / `ref` capture.
5. Purchase completeness kept switched off (medium): server quote, 单人票 sheet, 优惠码, participant row, trust row, seat-unlock steps.

## Decisions

- Gift claims and 兑换码: turn back on?
- 商家招商 in the editor: keep or hide?
- Chapter 商家承接: build behind the merchant switch now?
- Universal links: association file must be hosted (backend/ops).
- Referral credit from iOS: ungate the token alone?
- WeChat sharing: needs AppID, merchant ID, SDK.
- Chapter video: needs a video upload route?
