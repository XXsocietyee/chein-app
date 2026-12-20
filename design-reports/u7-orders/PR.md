## U7 · Orders / Checkout / Wallet / Passes — HTML parity (NATIVE-HTML-PARITY-1220)

Lanes: L13Orders, L14Wallet, L11Checkout, L12Passes (non-ticket pages). There are no `handoff/parity-ref-1220/` shots for these pages, so each reference was rendered from `proto/` (python3 -m http.server, Playwright 402×874, player dark). The renders are in `design-reports/u7-orders/ref/` (`<page>.png`, plus `@n` for each further screen of scroll). The script is `design-reports/u7-orders/shoot.js`.

**Native side-by-side:** this session runs on Linux and can't run the simulator. The native column has to be captured on the macOS lane (Grok Build) before merge. Compile status comes from `cheinui-compile.yml` on `ui/u7-orders`.

### 我的订单 (order-list) — ref `ref/order-list.png`, `order-list@1.png`
| Element | Present | Order | Size ±4 | Token | Image |
|---|---|---|---|---|---|
| Large title 我的订单 34 bold | ✓ | ✓ | ✓ | textPrimary | — |
| Filter chips (9) 36 pt pills | ✓ | ✓ | ✓ | primaryFill / white 8 % | — |
| 8 pt gap before first card | ✓ (was 16) | ✓ | ✓ | — | — |
| Card #121214, .5 hairline, r16, 14/14/12 | ✓ | ✓ | ✓ | textPrimary 3 % / 8 % | — |
| Cover 88×88 r8 | ✓ (was 118×74) | ✓ | ✓ | surface | order cover |
| Mode capsule 800 12/17, 0 6 pad | ✓ (was r5 orange) | ✓ | ✓ | accent on white 8 % · success on 14 % · ink2 on 10 % | — |
| Status right, tone colour | ✓ | ✓ | ✓ | L13ToneColor | — |
| Name 700 17, 2 lines, +6 | ✓ | ✓ | ✓ | textPrimary | — |
| Time row clock 12, ink3, +5 | ✓ (was ink2) | ✓ | ✓ | textTertiary | — |
| Address row pin 12, ink2, in text column, +5 | ✓ (was full width under cover) | ✓ | ✓ | textSecondary | — |
| Rule +12, .5 white 8 % | ✓ | ✓ | ✓ | textPrimary 8 % | — |
| 实付款：¥ 12 + 700 20 | ✓ | ✓ | ✓ | ink2 / ink | — |
| Action pills 36 pt, 12 600 | ✓ | ✓ | ✓ | white 14 % / primaryFill | — |

### 订单详情 (order-detail) — ref `ref/order-detail.png`, `@1`
| Element | Present | Order | Size ±4 | Token | Image |
|---|---|---|---|---|---|
| Hero 237 pt under the nav bar, black 25→86 % scrim | ✓ (was 300, ground scrim) | ✓ | ✓ | primaryText (black) | order cover |
| Amount 600 40/46 tabular | ✓ (was 34; scaled via UIFontMetrics) | ✓ | ✓ | textPrimary | — |
| Title 600 18 +4 · when 500 12 white 66 % +4 | ✓ | ✓ | ✓ (17) | textPrimary | — |
| Status pill 28 pt, black 55 %, tone text | ✓ (was tinted fill) | ✓ | ✓ | L13ToneColor | — |
| Notice card r20, 14/16, title 600 14, line 12 #A8A8A8 | ✓ (trailing status removed) | ✓ | ✓ | surface | — |
| Section titles 600 17, 24 top / 12 bottom | ✓ (was 20 bold) | ✓ | ✓ | textPrimary | — |
| Cards r20 #1C1C1E, 0 16 pad | ✓ (was r16) | ✓ | ✓ | surface | — |
| Rows 500 12, key #C7C7C7, value right, 14 v-pad, rule between | ✓ (was 15) | ✓ | ✓ | textPrimary 78 % / 8 % | — |
| 合计 row 600 ink / 600 17 | ✓ | ✓ | ✓ | textPrimary | — |
| Timeline card: 11 pt dots (done filled ink, current ring), 2 pt rule, 600 12 / 12 #C7C7C7 | ✓ (was 12 pt green/orange dots) | ✓ | ✓ | textPrimary | — |
| 报名与客服 padded card, h5 700 14 inside | ✓ (was section title + card) | ✓ | ✓ | surface | — |
| Danger outline 32 pt r12 | ✓ | ✓ | ✓ | destructive | — |
| 联系客服 / 复制订单号 pair 32 pt r12 #2A2A2C, 12 gap | ✓ (was 52 pt CheinButton) | ✓ | ✓ | white 12 % | — |

### 申请退款 (refund) — ref `ref/refund.png`
In the prototype this is the cy-danger-confirm card, not a form page, so the old reason / count / note form is gone.
| Element | Present | Order | Size ±4 | Token |
|---|---|---|---|---|
| Page dimmed to black 56 % | ✓ | — | — | primaryText 56 % |
| Card 320 max, r16, #4D4D4D, 12 % hairline | ✓ | ✓ | ✓ | textPrimary 30 % / 12 % |
| Title 取消报名？ 700 18 | ✓ | ✓ | ✓ (title3) | textPrimary |
| Body 14 #C7C7C7 + **server `refundDeadlineDisplay`** (sample: 可免费取消至 2026-12-11 19:30。) | ✓ | ✓ | ✓ | textPrimary 78 % |
| **三档退款规则 (OD #40)**: >24 h before start, full refund · within 24 h, 50 % · after start, no refund; the current tier gets a 当前 tag (samples only) | ✓ new | after body | — | primaryText 22 % inset |
| Icon rows (calendar / ⚠︎) 14, 12 gap, 12 inset | ✓ | ✓ | ✓ | #A8A8A8 / #C7C7C7 |
| 取消 (#141416) · 取消并退款 (destructive) 44 pt r16 700 16, 8 gap | ✓ | ✓ | ✓ | ground / destructive |
| 处理中... while submitting | ✓ | — | — | — |
| ✕ in the card | — system back instead (R1/R3, no hand-drawn close) | | | |
The rules sheet (退款规则) now lists the 50 % and after-start tiers. The old "within 24 h: no self-service" line is gone.

### 提现 (withdraw-apply) — ref `ref/withdraw-apply.png`
| Element | Present | Order | Size ±4 | Token |
|---|---|---|---|---|
| Balance card r22, 18 pad, 6 gap, 135° accent 28 % → indigo 22 % | ✓ (gradient end was accent) | ✓ | ✓ | accent / swipeMute |
| 可提现收益 13 · ¥ 34 bold · split 18 apart, 13 / 15 bold | ✓ | ✓ | ✓ | — |
| Note: white 6 %, r12, 12/14, 13, ⓘ 10 gap | ✓ (was surface 16 pad) | ✓ | ✓ | textPrimary 6 % |
| Note text: 提现由**主理人/商家**线下处理…不需要填写银行卡 | ✓ (OD #23/#41; the prototype still says 平台客服) | ✓ | — | — |
| **提现联系人 card**: initial avatar, name, role · org, 微信号 + 复制 capsule | ✓ new (OD #5/#23/#41) | after note | — | surface / primaryFill |
| 怎么提现 3 steps, 26 pt r12 white 12 % badges, 10 v-pad, 15 / 12 ink3 | ✓ (was 28 pt, 16 gap) | ✓ | ✓ | — |
| 提现记录 / 资金阶段说明 rows | ✓ | ✓ | ✓ | — |
| Bottom primary 联系主理人提现 → system alert with the counterpart's WeChat ID, 复制 / 返回 | ✓ (was the platform support alert) | ✓ | ✓ | white primary |
| No counterpart (live, until a counterpart read exists): state box, no withdrawal CTA | ✓ new (OD #41) | — | — | — |

### 提现记录 / 积分明细 (withdraw-history, points-history) — refs `ref/withdraw-history.png`, `ref/points-history.png`
| Element | Present | Order | Size ±4 | Token |
|---|---|---|---|---|
| History card #141416, r16, 8 pad, rows 68 pt / 12 pad / 4 apart, no rules | ✓ (was surface + inset dividers) | ✓ | ✓ | textPrimary 4 % |
| 提现到银行卡 14 regular · time 12 #C7C7C7 · amount 700 18 · status 12 tone | ✓ (was 15 medium / 17 semibold / ink3) | ✓ | ✓ | textPrimary 78 %, L14 tones |
| Points card #1C1C1E + 1 px white 8 % border, full-width rules, 12 16 rows | ✓ (was inset Divider) | ✓ | ✓ | surface |
| Points delta 700 14 ink (no green), balance 12 #C7C7C7 | ✓ | ✓ | ✓ | textPrimary |

### 我的发票 (invoice-list) — ref `ref/invoice-list.png`
| Element | Present | Order | Size ±4 | Token |
|---|---|---|---|---|
| Card 12 pad, r16, #1C1C1E, 1 px border, 24 apart | ✓ (was 16 pad, 12 apart, no border) | ✓ | ✓ | surface |
| Top row 40 pt: 发票申请 500 12 #C7C7C7 + status chip (24 pt, #0A0A0B, 700 12, blue / amber / grey) + rule | ✓ (was 15 semibold + tinted pill, no rule) | ✓ | ✓ | ground / accent / warning |
| 单位/个人 tag 17 pt, 800 12, blue / green on #2A2A2C + masked number | ✓ (was 26 pt white) | ✓ | ✓ | accent / success |
| Company name 700 18 | ✓ (was 17 semibold) | ✓ | ✓ | textPrimary |
| clock / doc lines 12 #C7C7C7, 6 apart | ✓ | ✓ | ✓ | textPrimary 78 % |
| Bottom rule +16, 开票金额：¥ 700 20, 撤回申请 / 查看详情 pills | ✓ (amount was 17) | ✓ | ✓ | — |

### 我的参与 (participation-list) — ref `ref/participation-list.png`
| Element | Present | Order | Size ±4 | Token | Image |
|---|---|---|---|---|---|
| Card min 168, r16, #1C1C1E, 24 apart | ✓ (was 16 pad HStack, 14 apart) | ✓ | ✓ | surface | — |
| Cover 216 pt fills the leading side, full height | ✓ (was a 118 pt square thumb) | ✓ | ✓ | — | record cover |
| 168 pt text panel on the trailing side (16 / 18 / 16 margin, 12 pad) over the cover edge | ✓ | ✓ | ✓ | — | — |
| Status 20 pt, r6, #2A2A2C, 700 12 | ✓ (was tinted capsule) | ✓ | ✓ | textPrimary 12 % | — |
| Title 700 18, 2 lines | ✓ (was 15 bold) | ✓ | ✓ | textPrimary | — |
| calendar / pin meta 12 #C7C7C7 | ✓ (was ink3) | ✓ | ✓ | textPrimary 78 % | — |
| 查看报名凭证 full panel width, 32 pt, r8, #2C2C2E, 600 12, +10 | ✓ (was 44 pt capsule beside the thumb gap) | ✓ | ✓ | textPrimary 12 % | — |
| AX sizes: cover above the text (no squeeze) | ✓ | — | — | — | — |

### 参与详情 (participation-detail) — ref `ref/participation-detail.png`
| Element | Present | Order | Size ±4 | Token | Image |
|---|---|---|---|---|---|
| Large title 参与详情, then the name 700 28 (`.xm-pd-top`) | ✓ (was title2 + date capsule) | ✓ | ✓ | textPrimary | — |
| soon: 距离路线开始还剩2天 badge 24 pt r8 amber | ✓ | above name | ✓ | warning | — |
| Card 12 pad r16: 91×85 r8 cover + 城市定向 accent capsule with pin + status capsule (22 pt, 600 12) + 13 px #C7C7C7 description | ✓ (was progress bar card, r22) | ✓ | ✓ | surface / accent | record cover |
| 我的角色卡 / 定向成绩 link cards (16 pad, r16, 600 16, 10 apart) | ✓ (was clue / receipt / order / badge cells + tile grid) | ✓ | ✓ | surface | — |
| Exit rule (soon / cancel): ⓘ + 14 px #C7C7C7 | ✓ | ✓ | ✓ | textPrimary 78 % | — |
| Bar: black, 开始游戏 (white, 1.35) + 联系客服 (#3A3A3C) / 取消参与 (red outline) / 去修改; host adds 核验扫码; 44 pt r10 600 15 | ✓ (was 52 pt CheinButtons over a gradient) | ✓ | ✓ | primaryFill / destructive | — |

### 结算 (checkout) — ref `ref/checkout.png`, `@1`
I checked it against the reference. It was already at parity: notice, 参与人信息, 活动信息 64 pt cover, 费用明细 card, 包含内容, 退款规则 three tiers, 优惠码, consent + docked ¥ / 付款. The only change is the 50 % row's English. The refund confirm card now uses the same tier wording.

### Not done in this PR (next pass)
- L12 market / pass / membership / library / gift / reveal: only checked against the references, not rebuilt (most of the prototype's product art is missing in the render).
- 申请开票 / 发票详情 / 发票抬头 / 编辑抬头, 结算成功, 选择参与人: not re-checked in this pass.

### Rules
`python3 Tests/ContractChecks/check_native_rules.py CheinUI/Sources App --baseline Tests/ContractChecks/native-rules-baseline.json` → exit 0, 792 total (no increase).

### Data notes (for backend / QA)
- `L13OrderFacts.refundDeadline` ← `ProfileOrder.refundDeadlineDisplay` (one line in `App/CheinDataL13OrdersLive.swift`).
- The withdrawal counterpart (`L14Session.counterpart`) has no live source yet. Live shows the no-counterpart state until a backend read for the organiser's or merchant's WeChat exists.
