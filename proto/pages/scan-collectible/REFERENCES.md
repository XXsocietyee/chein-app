# Scan-to-collectible (bet 2) — references per page

Every page in `proto/pages/scan-collectible/` follows a named reference. Nothing here is designed from scratch.
The Mobbin flows were opened on 2026-12-18, and their screens were looked at one by one (they're kept outside the repo,
not committed). Mini-program sources are read-only (`~/chengyin-promo/chengyinhub-xcx`).

| Reference | Link | Screens looked at |
| --- | --- | --- |
| Apple Store · Placing an object | https://mobbin.com/flows/31620620-6440-4eec-9e3f-bef7655257c3 | 6 screens: coaching cube → "More light required" → object placed |
| IKEA · View in room | https://mobbin.com/flows/d11e87bc-df4f-45d5-9dd9-31ae313542d5 | product page "View in 3D / View in room" → "Move iPhone to start" plane → "Continue to move iPhone" → placed |
| Best Buy · item chips | https://mobbin.com/flows/78314d65-b432-45df-a988-a3eeb0f39236 | AR item with floating round chips (info / cart / compare / ×), 3D ⇄ AR segmented, bottom tool row, "More you might like" sheet |
| IKEA Kreativ · Scanning a room | https://mobbin.com/flows/f6698e22-1ee6-4c36-a0a0-84df71c0c3bc | intro card + Get started → "Get ready · 1 of 5" bullets + Next step → rotate hint → "How does it look? · No, retake / Yes, continue" → "Find the floor" → "We couldn't find your floor" error |
| CapWords · sticker result | https://mobbin.com/flows/64d167d2-7622-4104-838d-e0fdb471fe96 | capture frame → "Recognize this photo?" → sticker pops out with a glow → name + sub → day grid of stickers with a black blob for the one not recognised yet |
| Karen X. Cheng · #3Dpunch / 3D reveal | https://www.linkedin.com/posts/karenxcheng_lidar-photogrammetry-3dpunch-activity-6889992184326705152-F9wI | live phone video that freezes and turns into an orbit around a Polycam scan; shot and cut on the phone |
| Mini-program merchant home | `pages/merchant/index/index.wxml` | hero (Hi，店名 · 营业中), four round quick actions, then block-level to-do rows `rv-aftercare-alert` ("有 N 笔售后待回应 >") |
| Earlier lane (AR import) | `proto/pages/topic-template/ar-3d.js` | the review labels 待审核 / 已通过 / 未通过, the privacy gate, the dark camera shell `.arp` |

## Page → reference

### Merchant

| Page / state | Follows | What is copied |
| --- | --- | --- |
| `sc-merchant-home` (all states) | Mini-program merchant home | Same hero, the same four quick actions and order (扫码 · 客户 · 财务 · 更多). The new entry is one more **block-level row in the `rv-aftercare-alert` style**, placed under the quick actions where the mini-program puts timed to-dos. The live state turns that row into a two-number row (本周被找到 · 收藏者). No restyle. |
| `sc-make` · `intro` | IKEA Kreativ intro ("Design in your own space" card + black Get started pill) | A hero card on top, a short line, then one primary pill (开始扫描) and a secondary pill (导入已有模型). A help line at the bottom, the same as IKEA's "Need help?". |
| `sc-make` · `ready` | IKEA "Get ready · 1 of 5" | Camera behind, bottom card with a step counter, a bold title, 3–4 bullets, and one full-width button (下一步). |
| `sc-make` · `capturing`, `low-light` | Apple Store coaching + Object Capture | The capsule hint at the top ("More light required" → 需要更多光线), and the centred coaching line ("Continue to move iPhone" → 绕着它慢慢走一圈). The ring of ticks around the object is the iOS Object Capture dial. |
| `sc-make` · `flip` | IKEA "How does it look?" | A two-choice card: a secondary outline pill and a primary pill (跳过 / 翻过来再扫一圈). |
| `sc-make` · `processing`, `process-error` | IKEA processing → "We couldn't find your floor…" error | A spinner and one line during processing. On error, the reason is in plain words and there are two ways on (重新扫描 / 导入已有模型). |
| `sc-make` · `import`, `heavy`, `blocked` | Earlier AR lane model card (`ar-3d.js`) | The same model preview card, file meta line, warning banner and blocking banner. The numbers follow native `cursor/ar-creator`: warn at 10 万 faces / 2048 px, block at 30 万 / 4096 / 50 MB, and USDZ is the app format (GLB gets converted). |
| `sc-make` · `details` | IKEA product page (title, one line, price chip) + iOS grouped form | The model on top with the 3D ⇄ AR switch ("View in 3D / View in room"), then grouped rows: 名字, 一句故事, 稀有度 (C picker), 在哪能找到 (locked: 只在本店). |
| `sc-make` · `preview` | Apple Store placing → placed object, IKEA View in room | The same full-screen camera with a round × top-left, AR / 物体 segmented control in the top centre, and the object on the floor. Adds a bottom dock (返回修改 / 提交审核). |
| `sc-make` · `submitted` | CapWords result (sticker + glow + name) | The sticker pops out with a soft glow, with its name and the status under it (待审核). One primary pill (回到商家首页). |

### Player

| Page / state | Follows | What is copied |
| --- | --- | --- |
| `sc-find` · `coaching`, `low-light` | Apple Store placing an object | Black camera, round × top-left, `AR | 物体` segmented control in the centre, the round button top-right (Best Buy "Help" → 帮助), the coaching glyph with "继续移动 iPhone", and the "需要更多光线" capsule. |
| `sc-find` · `placed` | Apple placed object + Best Buy item chips | The object on the floor with a **row of round glass chips** floating above it (ⓘ 故事 · 物体 · ×), copied from Best Buy's chip cluster. At the bottom is one white primary pill, 收下. |
| `sc-find` · `object` | Apple "Object" mode | The same object on a plain dark stage. Drag to turn it. |
| `sc-find` · `collected`, `hidden` | CapWords sticker result | The glow behind the sticker, the name, a small sub line, then a line under it (已收进我的城市收藏 · 第 23 位收藏者). Two actions: 看看收藏 · 做一段回顾片. |
| `sc-find` · `not-here`, `ended`, `already` | IKEA error card ("We couldn't find your floor") | One plain sentence saying why, and the next step (导航过去 / 去收藏里看看). |
| `sc-find` · `consent` | Earlier lane privacy gate (`ar3-privacy`) | A C sheet with a bullet list, a pinned grey legal line, and a white primary pill (同意并继续) with a secondary pill. The cn region adds the PIPL 单独同意 line. |
| `sc-collection` | CapWords day grid (stickers + black blob for the unknown one) | A free-flowing sticker grid with a name under each one. Items not yet found are **solid black silhouettes** of the same shape, labelled ？？？. District filter chips sit on top (iOS chips), with a count in the header. |
| `sc-item` | IKEA product page ("View in 3D" / "View in room" pills under the object) + CapWords sticker | Sticker / model on top with two pills (在 AR 里看看 · 转一转). Below it: name, one story line, a rarity chip, then grouped rows for 在哪找到的 (the real shop, its address and district), 商家, and 哪天找到的. |

### Reveal clip (removed 12-19 — owner review round 2: no recap video, no 9:16 export)

| Page / state | Follows | What is copied |
| --- | --- | --- |
| `sc-clip` · `video` | Karen X. Cheng #3Dpunch | A 4-shot storyboard: ① a live push-in on the shop front → ② the freeze, then the orbit as the model "punches" in → ③ the stamp lands → ④ an end card with the city and shop name. The preview plays it as a loop. The strip under it shows the 4 shots with their seconds. |
| `sc-clip` · `card` | CapWords sticker on a plain card | A 3:4 card with the sticker, its name, the shop, the city and the date. |
| `sc-share` sheet | iOS share sheet (`UIActivityViewController`) | A preview row on top, a row of app targets, then action rows. The targets depend on the region: cn 微信 · 小红书 · 抖音 · 信息, us Instagram · TikTok · Messages · WhatsApp. There's no reward for sharing, and the sheet doesn't mention one. |

## Pop-up types (A–F, `handoff/LANE-POPUPS-TALL.md`)

| Pop-up | Type |
| --- | --- |
| 稀有度 picker (3 options), 记下你在哪儿找到的 consent, collectible stats (merchant), silhouette hint | C medium sheet |
| How the collectible works (merchant rules) | D tall sheet |
| 导航过去 (map apps), 更换模型, … more on the merchant row | B action sheet |
| 下架这个收藏品？ | A alert (destructive) |
| Scan / make flow, player AR find, reveal clip | E full-screen (the page itself, no tab bar) |
| My city collection → item detail | F push |
