# Pop-ups v2 (glass) + retire all-access passes — report

Branch `proto/popups-glass`. HTML only (`proto/`). Not pushed. `proto/dist`, `games/`, and `inventory.json` were not edited. The live prototype is the page scripts loaded by `proto/index.html`, not the prebuilt bundle.

Checked with `node` `vm.Script` on every edited JS file, then in simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD` against `python3 -m http.server 8840 --bind 127.0.0.1 --directory proto`.

## What changed

Shared pop-ups in `proto/proto.js` and `proto/proto.css` now apply to every page:

- Centred dialog: translucent card (`rgba(30,30,32,.55)`, 30px blur, 1px `rgba(255,255,255,.08)` border, 36px radius, top highlight). Bold centred title, grey body, full-width white pill, then grey `#5A5A5C` pill. A destructive confirm stays the red danger pill.
- Bottom info card (one action): grabber, centred title, grey body, one white **知道了**. No second cancel pill. Multi-action sheets (share / report) keep their actions in the same glass card, with a grey cancel. A solo destructive action is not replaced by 知道了.
- Verify / result cover: round × at the top left, large centred icon and title, grey body, white pill and outlined pill (`1px #3A3A3C`) pinned at the bottom. Colour / create-theme sheets (`[data-ct]`) and the poster cover are not restyled as results. `?pop=verify` opens a sample so this layout can be reviewed.
- Search + list sheets (a `.searchf` plus `.cell` / `.group` / `.lrow`): round dark search field, round × beside it, 62px rows, no separators, first row highlighted. Composer rows that only reuse `.searchf` are left alone. The city picker page uses the same search bar and row treatment.
- Form fields: dark card `#1C1C1E`, radius 22, label inside the card, grey hint under the card. Invalid fields are `#3A1212` with a red `ⓘ` line under them.
- Agreement / privacy / terms copy sits in a `.dock-legal` pinned to the bottom of the phone (fixed against `#stack`), above the action pills, and does not scroll with the page. Links are the same grey, underlined. On sheets the dock stays at the bottom of the card while the rest scrolls. Reduce Transparency still paints the dialog and the bottom card as solid `#1C1C1E`.

English keys were added in `proto/i18n.js` only for the new copy (retired titles, ticket wording, the verify sample, “已打开链接”).

## Passes removed from live pages

Entry points into the pass market were removed. Topic tickets and single-topic purchase stay.

| Where | What went away |
| --- | --- |
| Home feed, threads feed | 上海通票 store card |
| Threads | sponsored 城市通行证 post; toast “打开应用：城瘾通行证” is now “已打开链接” |
| Club mine | 获取通票 button (创建俱乐部 and 成为主理人 stay) |
| Journey settle | 城市通行证 · 30 天 row |
| Account | “已购通行证…” is now “已购门票、订单和券都保留在账号里，不会丢” |
| Topic | perk, banner, refund note, and merchant rules now say 门票 / 订单 |
| Play session | “请先购买本主题门票后再开始” / 获取门票. The state key is still `need-pass`; the label is 需购票 |
| Orders and invoices | 单人通行证 is 单人票 |

Pass-only pages stay registered for the review panel. Their titles (and the large title on screen) are marked retired. The product copy inside those pages is unchanged, and they are no longer linked from the rest of the player UI.

- 通行证（已退役） — `market`
- 通行证详情（已退役） — `market-pass`
- 通行证订单（已退役） — `market-pass-order`
- 城瘾30天通行证（已退役） — `market-membership`
- 游戏主题库（已退役） — `market-library`
- 领取礼品（已退役） — `market-gift`
- 通行证开场（已退役） — `pass-reveal`

## Pages touched

`proto/proto.js`, `proto/proto.css`, `proto/i18n.js`, and:

`pages/core/roots.js`, `pages/onboarding/onboarding.js`, `pages/member/settings.js`, `pages/member/account.js`, `pages/channel/threads.js`, `pages/channel/discord2.js`, `pages/clubs-a/ops.js`, `pages/roam-journey/journey.js`, `pages/home-search/search.js`, `pages/home-search/merchant.js`, `pages/ticketing-a/market.js`, `pages/ticketing-a/checkout.js`, `pages/ticketing-a/activity.js`, `pages/ticketing-a/participation.js`, `pages/ticketing-a/official-ops.js`, `pages/ticketing-b/00-shared.js`, `pages/ticketing-b/invoice.js`, `pages/topic-template/topic.js`, `pages/topic-template/publish-template.js`, `pages/gameplay/play-session.js`, `pages/gameplay/_common.js`.

Agreement docks: login, home privacy gate, onboarding account gate, settings privacy and deregister, checkout, activity policy, topic checkout sheet, publish-activity step 3, merchant apply step 4, participation and official-ops privacy sheets, create-server.

## Review

Serve `proto/` on port 8840, then open these in the simulator. Add `&v=` plus any number if Safari is showing a cached copy.

- Dialog — `http://127.0.0.1:8840/index.html?phone&pop=dialog#/login`
- Action sheet — `http://127.0.0.1:8840/index.html?phone&pop=asheet#/login`
- Info card (知道了) — `http://127.0.0.1:8840/index.html?phone&pop=done#/login`
- Verify cover — `http://127.0.0.1:8840/index.html?phone&pop=verify#/login`
- Login and terms dock — `http://127.0.0.1:8840/index.html?phone#/login`
- Field error — `http://127.0.0.1:8840/index.html?phone#/login?state=error`
- Privacy gate — `http://127.0.0.1:8840/index.html?phone#/privacy?state=pending`
- Checkout dock — `http://127.0.0.1:8840/index.html?phone#/checkout`
- City picker — `http://127.0.0.1:8840/index.html?phone#/city-picker`
- Search + list sheet — `http://127.0.0.1:8840/index.html?phone&sheet=mi-claim#/merchant-intro`
- Retired market — `http://127.0.0.1:8840/index.html?phone#/market`
- Club mine (no 获取通票) — `http://127.0.0.1:8840/index.html?phone#/club-mine`
- Journey settle (no pass row) — `http://127.0.0.1:8840/index.html?phone#/journey-settle`

Simulator check: dialog, action sheet, 知道了 card, and verify cover match the glass spec. Login error shows the red field and a left-aligned `ⓘ` line. Privacy and checkout keep the grey agreement pinned above the pills while the page scrolls. The claim sheet is a search + list card with the × beside the field and the first row highlighted. Market’s title reads 通行证（已退役）. Club mine and journey settle no longer offer a pass.
