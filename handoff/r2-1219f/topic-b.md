# R2 owner-1219f · topic-b — publish editors, game import, AR model import

File: `proto/pages/topic-template/zzz-r2-1219f-b.js` (R2 kit `P.r2` + `P.c7`, direction A tokens, player side dark).
Screenshots: scratchpad `topic-b/final` (every state zh, key states en), before shots in `topic-b/before`.
References: NRC / Strava spacing, Telegram Settings (inset-grouped Form), iOS Form/Section/TextField/Picker/Toggle.

How the live editors keep working: publish-topic / project-edit re-render through `def.render`, so the new markup drives the
page's own delegated `[data-ttact]` actions (state from `P.tt.pub` / `P.tt.fabuState`). template-editor / publish-activity
repaint themselves with the mini-program markup (`paintED` / `paintAC`), so their form states keep that markup, re-skinned
with scoped CSS plus a DOM fix-up that re-runs after every repaint (MutationObserver); their edge/result states are rebuilt.
game-import and station-reveal are rebuilt completely (render + bind + sheets with their own state).

### publish-topic · 发布主题 — class S
| Part | Before | After | Source (§7 site · component) | iOS equivalent |
|---|---|---|---|---|
| Header | clear nav, name as 28 pt textarea, "已存本机" pill | large title 发布主题; nav: 地图 · 预览 · ⋯ (保存草稿 / 从模板开始 / 清空) | — | NavigationStack large title, toolbar items, Menu |
| Name | bare textarea with red * | Section 主题名称 → TextField row; footer 必填 + save state as dot + word | kobra · Form / Input; affectui · Form Field | Form Section(header:footer:) + TextField |
| Topic settings | entry card + two big tiles (模式 / 票务) + 角色 card with faces | one inset list: 主题详情 (cover thumb, missing count), 模式, 票务设置 (还差 n 项 red), 角色, 角色露面 toggle | kobra · Item | List rows + LabeledContent + Toggle |
| Chapters | cards with tag pills, three buttons per card | one inset list per chapter: seal-numbered header (dot 剧情已写/缺剧情 · n 站 · 玩法 n/n), stop rows (game cover, address · game), inline actions 创建节点 · 章节设置; long-press reorder kept | kobra · Item, Badge (dot + word); A seal | List sections, NavigationLink rows, .onMove |
| Add chapter / prologue | dashed pills | accent rows | kobra · Item | Button rows in a Section |
| Unsorted items | grey group | Section 待编排 rows | kobra · Item | List |
| Bottom bar | list/map tab dots + 保存草稿 + 下一步 | one 下一步 in R.cta; map/preview in the toolbar, 保存草稿 in ⋯ | — | .safeAreaInset + .glassProminent |
| Undo | sticky dark pill | same, tokens | beui · Animated Toast | kit banner |
| Result / status cards | coloured result cards with paragraphs | inline status (dot + word + ≤ 18-char line + trailing action) or a result screen with one action | affectui · Empty State; boardui pill badge | ContentUnavailableView / Label + circle.fill |
| Published moment | green check card | perforated stamp cover + cinnabar seal (stamp-in) + serif moment title + 章节/站点/票种 rows | A 朱印 seal; affectui · Stat Card | content H moment + LabeledContent |
| Draft / conflict / warnings | dialogs with long paragraphs | same dialogs, short copy (title + one line) | transitions.dev · Modal | .alert / .confirmationDialog |
States: normal (Form, 下一步) · step2 (story flow in place, nav back → normal, toolbar 预览) · step3 (票务设置: 档期 / 合作 toggles, segmented 组队时机, stepper / 票种 rows / 实名 TextFields, footer validation, CTA 发布) · loading (skeleton) · draft, saved-cloud (status 草稿已存云端 · 我的项目) · submitting (spinner, 内容安全检查 → review) · review (已提交审核 + 审核中 dot, topic row → preview, 撤回 row, CTA 查看我的项目) · rejected (status 未通过 + reason + 申诉, CTA 重新提交) · failed (票务设置 + status 发布失败, CTA 重试) · signed-out (R.signedOut) · published-ok / published-fe / merchant-ok (seal moment) · publish-unknown (result screen, 去我的项目确认) · save-unknown / save-kept / draft-fail / rejected-unsaved / draft-recheck (status + retry/save) · draft-conflict / resume-unknown / exit-blocked / resave / remap / onsale / publish-warn / copy-notice / staging (editor + short dialog; resave also a status row; staging shows 待编排).

### project-edit · 编辑主题 — class S
Same renderer as publish-topic (mode edit).
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Edit notice | blue banner paragraph | status 编辑已发布的主题 · 保存后重新审核 | kobra · Badge | Label + circle.fill |
| Locked (on sale) | lock banner + 为什么 button | status 已开售 · 部分锁定 + 为什么 (alert); locked rows open the alert | affectui · Decision Card | .alert |
| ⋯ menu | long dialog copy | 保存修改 / 分享 / 项目详情 / 取消发布 / 下架 (destructive, short alerts) | — | Menu |
| Off sale | result card with two buttons | status 已下架 + 处理退款, CTA 重新上架 | — | — |
States: normal, step3 (CTA 提交审核), loading, error (R.error 重新加载), no-permission (R.empty 我的项目), submitting, review (撤回 → normal), rejected, published (status 已上架 · 售票中 + 分享, locked editor, CTA 保存修改), off-shelf, draft, edit-published / edit-local (seal moment; edit-local adds status 之后的修改还在本机 · 继续编辑), merchant-ok, publish-unknown, save-unknown, save-kept, rejected-unsaved, draft-conflict, resume-unknown, exit-blocked, resave, remap, copy-notice, staging (as publish-topic).

### publish-map · 地图 — class H
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Map | blank beige panel + bottom tab bar, 保存草稿, 下一步 | dark Shanghai map (assets/gameplay/map-9914601-dark), route as a dashed cinnabar line, stops as numbered seals with names | kobra · Region Map, Marker; A seal | Map + Annotation + MapPolyline |
| Summary | — | glass card: route name · n 章 · n 站 | bencho · Route covered | .sheet detent / safeAreaInset card |
| Bottom back / 下一步 | in content | removed; system back returns to the editor | — | system back |
States: normal · empty (card: 还没有站点 · 回到章节添加) · no-permission (card row: 定位未开启 · 地图停在市中心 · 开启).

### publish-template · 创建节点玩法 — class H (intro)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Orbit of game covers | kept | kept (own bind), wash tinted cinnabar | inspora motion | content layer |
| Copy | two 24 pt lines | kicker 节点玩法 + serif moment title + one line | A moment type | .largeTitle custom serif |
| Actions | 开始创建 + red error cards | one 开始创建 (R.btn primary) + plain 导入已有游戏 → game-import (owner #16) | — | .glassProminent + plain Button |
| Errors | red cards with paragraphs | inline status + 重试 | kobra · Badge | Label |
States: normal · loading (skeleton) · error (orbit + status 精选示例没加载出来 · 重试) · empty (off seal 玩, no orbit) · failed (status 创建页没有打开 · 重试).

### template-editor · 编辑玩法 — class S
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Section headers | 17 pt bold + grey 移除 pills | 13 pt section headers, 移除 as accent text | — | Section header |
| Boxes / rows / inputs | bordered dark boxes, filled inputs | inset-grouped cards (22 pt), 64 pt rows, borderless inputs with hairlines | kobra · Form / Input / Textarea | Form + TextField / TextEditor |
| Errors | red boxes + messages | red hairline + footer message | affectui · Form Field | section footer |
| Banners (draft / rejected / failed) | coloured banners with paragraphs | inline status at the top (dot + word, reason line for errors, own button as trailing action) | kobra · Badge | Label |
| AR model import | entries.js row lost on every repaint | first-class 扫码 · 显形 → 显形与 3D 模型 row under 参与方式, re-inserted after every repaint | kobra · Item | NavigationLink |
| Bottom bar | 保存草稿 · 查看预览 · 发布玩法 | one 发布玩法 (重新提交 when rejected); draft + preview in ⋯ | — | safeAreaInset button |
| Game picker sheet | white sheet on a dark app | dark tokens | — | .sheet |
States: normal (fresh: game sheet, dark) · loading · error (R.error 重新加载) · load-access (R.noPerm) · load-op (R.empty 我的玩法) · load-invalid (R.empty 返回) · draft (status 草稿已保存) · submitting (spinner → review) · review (已提交审核, game row → preview, 继续编辑 row, CTA 查看我的项目) · rejected (status 未通过 + 修改后重新提交) · failed (status 玩法没有发布成功 · 重试) · signed-out.

### publish-activity · 发布活动 — class S (3 steps in place)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Step caption | "1 / 3 · 基本信息" | removed; large title names the step (基本信息 / 活动内容 / 票务与合作); nav back chevron goes to the previous step (page's own acgo) | affectui · Stepper Form (no pill row) | NavigationStack inside the flow |
| Fields | label + bordered box | section header + inset-grouped row, borderless input, red footer on error | kobra · Form / Input | Form + TextField |
| Summary paragraph | 发布前摘要 | removed | — | — |
| Add ticket / collaborator | pills | accent rows | kobra · Item | Button row |
| Failure banners | red banners at the bottom | inline status at the top with 重试 | kobra · Badge | Label |
| Bottom bar | dark bar | R.cta (下一步 / 发布 / 保存) | — | safeAreaInset |
| Success | check + two buttons, auto-push after 2 s | seal moment (stamp cover + 成/改 seal) + meta + one CTA 查看项目, no auto-push | A seal | — |
States: normal · step2 · step3 · identity (实名 fields) · editing (CTA 保存) · failed / net-fail (status + 重试) · submitting (spinner → success) · success / updated (seal moment) · checking / loading (skeleton) · load-error (R.error) · error (R.error 暂时无法确认身份) · signed-out · no-permission (R.empty 需要主理人身份 · 申请成为主理人) · tpl-loading / tpl-error / tpl-empty / collab-error / collab-empty / collab-more (form + the page's sheet in that state).

### publishkit · 发布 — sub-package placeholder
States: normal — spinner while the page's own bind bounces to the home tab (unchanged behaviour).

### game-import · 导入游戏 — class S (owner #16 required, rebuilt)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Source | "选择上传方式" picker field | Section 游戏来源: 粘贴链接 / 扫描二维码 / 从「文件」选择 rows; footer rights line | kobra · Item | List + PhotosPicker-like file importer |
| Reading / checking | spinner rows | timeline rows (✓ / spinner / clock) 读取游戏 · 安全检查 · 适配手机 | affectui · Workflow Run Timeline | List rows with SF state symbols |
| Check result | five icon rows | stats 4.2 MB · 12+ · 0 外部跳转 + rows 安全检查通过 / 会用到定位 / 试玩 | affectui · Stat Card | Grid + List |
| Info form | big filled boxes | stamp cover + screenshot rail; TextField 名称 (counter), Picker 分类, TextEditor 简介, footer validation | kobra · Form; A stamp | Form + TextField / Picker / TextEditor |
| Confirm / failure | centred card / action sheet | alerts (导入「…」？ / 这个游戏读不出来 · 换一个) | transitions.dev · Modal | .alert |
| Done | check badge + two buttons | seal moment: stamp cover with an unstamped 游 seal, 审核中 · 通过后盖印, timeline 已导入 → 审核 → 通过 · 盖印, CTA 用它做玩法模板 | A seal, affectui · Timeline | content H moment |
| Sheets cat / up | custom pills | segmented groups + radio rows; file sources | iOS segmented, kobra · Item | Picker(.segmented) + List |
States: normal · filled (info filled, no source) · reading → checking → ready (auto) · confirm (alert) · failed (red dot 读不出来 + footer + alert) · done · signed-out.

### station-reveal · 显形 — class S + H preview (AR model import, owner #16, rebuilt)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Station | grey subtitle | seal-numbered station row | A seal, kobra · Item | LabeledContent |
| Reveal picture / width | filled tile + fake slider | image tile with 更换 chip; Slider row with value | — | PhotosPicker + Slider |
| Mode | big picker button + paragraph | Picker row → sheet (radio rows); footer ≤ 18 chars | kobra · Item | Picker (navigationLink style) |
| Import | dark card rows | 从「文件」导入 / 从扫描 App 导入 / 怎么做 3D 模型 rows | kobra · Item | fileImporter + ShareLink import |
| Uploading / converting | spinner + bar | row with spinner + one progress bar | boardui · Agent progress | ProgressView(.linear) |
| Model preview | stage + chip + banners | 3D stage (drag to turn) + status (dot + word) + 文件/大小/面数/贴图 rows (heavy values amber) + 转动 / 替换 / 删除 rows | kobra · Badge; LabeledContent | RealityView preview + LabeledContent |
| Approved | green chip | cinnabar 显 seal stamps onto the stage (stamp-in) + 已通过 status | A seal moment | content moment + .sensoryFeedback |
| Rejected | red banner paragraph | status 未通过 · 像是 AI 生成的模型 + 原因 alert; CTA 重新提审 | affectui · Decision Card | .alert |
| Sheets | ar3-mode / howto / fromapp / share / privacy | sr-mode / sr-howto (steps, kv rules, ⓘ 审核与授权) / sr-fromapp / sr-share / sr-privacy | kobra · Item, Form | .sheet detents |
States: normal (PLANE) · off · marker (识别图 section) · privacy (privacy sheet) · uploading → review · converting → usdz (USDZ → GLB row) · review · usdz · heavy (status 模型偏大) · too-big (status 文件太大 + red footer) · approved (seal) · rejected · shared (received-model sheet).

### ar-reveal · 显形 · AR — class C (camera view kept)
| Part | Before | After | Source | iOS equivalent |
|---|---|---|---|---|
| Exit | "‹ 退出" text pill | glass ✕ at the leading edge + centred status capsule (dot 显形 · AR / 已显形) | — | .fullScreenCover + cancellationAction |
| Pill / bubble | grey glass | warm glass tokens; 改成叠图 as a white capsule | — | glass functional layer |
| Placed moment | text bubble | 显 seal stamps in, place name + reply | A seal moment | content + .sensoryFeedback |
States: normal (aim frame) · plane-find → plane-found · plane-placed · marker-find → marker-tracked · fallback (picture overlay).
