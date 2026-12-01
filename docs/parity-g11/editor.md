# G11-editor: theme editor and merchant screens on the design system

Branch `parity/g11-editor`, from `origin/parity/g11-ds` (`74c868fba`, has `feat(ds): G11 设计系统 API v1`). Brief: `docs/parity-g11/briefs/editor.md` (on `parity/g1-briefs`). Spec: `docs/design-ref/DESIGN-SYSTEM.md`; usage guide `docs/design-system.md`. Reference for the editor: our mini-program only (`chengyinhub-xcx/pages/publishkit`, `pages/publish/*`).

No Swift compiler in this container: every Swift change below is uncompiled and has no screenshot. See section 6.

## 1. Screens

Lint count = `tools/check_design_lint.py` G11 hits (system button style / custom button style / light background).

| Screen group | Files changed | Before | After | Lint before | Lint after |
|---|---|---|---|---|---|
| Theme editor: project editor (MP `publishkit`, `publish/fabu`): `ProjectEdit*`, `ProjectNode*`, `ProjectInitialState*`, `StoryRuleEditorView`, `MPGap/AccountPublish/*`, `TopicLocationTodosSection`, `TopicTemplateUseSection` | 31 | system `.borderedProminent` / `.bordered` / `.borderless` buttons, `.controlSize`; system discard dialog; raw `.sheet` | `.buttonStyle(.cy(kind, size))`; NPC discard confirm is `cyModalConfirm`; sheets through `cySheet` | 86 | 0 |
| Theme editor: template / game authoring (MP `publish/temp`, `publish/template-intro`): `TemplateAuthoring*`, `Template*Editor`, `EditorKit*` | 13 | system buttons; capsule chips drawn with `.buttonBorderShape(.capsule)`; system discard dialog | DS buttons; chips are S pills (primary when selected, secondary otherwise); discard confirm is `cyModalConfirm` | 34 | 0 |
| Publish entry, modes, AI draft, lifecycle: `Publishing*`, `PublisherLifecycleViews`, `AICreationHubView`, `Creator*`, `RewardCouponSelector`, `ActivityPublishingWizardView` | 12 | system buttons; system alert for 放弃未发布的活动？; raw `.sheet` | DS buttons; abandon confirm is `cyModalConfirm` (same identifiers); `cySheet` | 51 | 0 |
| Activity cover authoring (MP `publish/activity`): `ActivityCoverAuthoringView` | 1 | system buttons | DS buttons | 8 | 0 |
| Workshop / mods (creator side): `Workshop*`, `Mod*` | 10 | system buttons | DS buttons | 30 | 0 |
| Merchant coupons and cooperation: `CouponManagement*`, `Cooperation*`, `MerchantCoop*` | 7 | system buttons | DS buttons | 23 | 0 |
| Merchant workbench, city / game nodes, content, customers, templates, gates: `Merchant*` | 26 | system buttons; tinted `.bordered` reason picker; system pause dialog | DS buttons; reason picker is primary when chosen, secondary otherwise; pause confirm is `cyModalConfirm` | 94 | 0 |
| Total | 100 | | | 326 | 0 |

All 451 files of the lane (editor, publish, workshop, merchant) report 0 G11 lint hits. Tree total: system button style 2041 → 1715, files with hits 551 → 455.

## 2. Mapping used

| Before | After |
|---|---|
| `.buttonStyle(.borderedProminent)` | `.buttonStyle(.cy(.primary, size))` |
| `.buttonStyle(.bordered)` | `.buttonStyle(.cy(.secondary, size))` |
| either of the two with `role: .destructive` or a red tint | `.cy(.destructive, size)` |
| `.buttonStyle(.borderless)` on one text button | `.cy(.text, .s, fullWidth: false)`; `.cy(.destructive, .s, fullWidth: false)` when the role is destructive |
| `.buttonStyle(.borderless)` on a container, or on a button with an icon / multi-line label | `.buttonStyle(.plain)` (each control keeps its own tap target in the row); destructive children get `CYDS.Tone.danger` |
| `.controlSize(.large)` | size `.l` (full width) |
| no control size / `.regular` | size `.m`, `fullWidth: false` (the layout the system button had) |
| `.controlSize(.small / .mini)` | size `.s`, `fullWidth: false` |
| `.buttonBorderShape(...)` | removed (every DS button is a pill) |
| buttons in `ContentUnavailableView` actions | wrapped in `CYStateActions { }`, size `.m` (the state kit's size) |
| `.sheet(isPresented:/item:)` | `.cySheet(isPresented:/item:)` |
| simple destructive `.confirmationDialog` / `.alert` | `.cyModalConfirm(...)` (MP `cy-modal`, buttons pinned) |

## 3. Two worlds

| Item | State |
|---|---|
| Merchant side | Forced light for the whole window by `roleTheme(.merchant)` at `SessionMerchantRootContainerView` (done in ds-core). This lane moved the merchant screens' controls onto the DS; they read `CYDS.Tone` light values. |
| Editor pages (`themeDomain(.topicEditor)`) | Inside the player shell, so dark with the player window. Not changed here. |
| Route-look tokens | None used by this lane's files outside the play surfaces. |

## 4. Mini-program comparison (editor structure, fields, order, copy, flow)

Read-only comparison of the MP wxml against the SwiftUI bodies and the zh string catalogs. Four rows were re-checked by hand against both sources (选择类别, 选择活动地点, the `publish/temp` bottom bar, the `publishkit/index` placeholder); the rest is one pass and not re-checked. **No structure, field or copy was changed in this lane**: the brief says to keep the content of the MP parity work, and none of it can be compiled or screenshotted here. The differences below are open.

`pages/publishkit/index` is a subpackage placeholder that relaunches to home (`index.js:3-6`); the editor is `pages/publish/*`.

| MP page | Native | Same | Different (MP → native) |
|---|---|---|---|
| Entry sheet `components/cy/publish-sheet/index.wxml:9-12` | `PublishTabRootView.swift:128-152` | 自由探索 · 城市定向 · 互动 | Native has an extra first item 用 AI 创作 and no 返回 item |
| `publish/fabu` main page | `ProjectEditView.swift` | Order: name (未命名主题), 主题详情, 模式 / 票务, 角色, place to-dos, chapters | 模式 card with 切换 → non-tappable row plus a separate 选择主题模式 button; 票务设置 / 编辑 → summary under a 设置 header; section 章节 → 章节与节点, empty copy and 添加章节 differ; 内容 / 地图 toggle in the bottom bar → 列表 / 地图 under the name |
| `publish/fabu` bottom bar and flow (`index.wxml:923-928, 1669`) | `ProjectEditView.swift:666-684`, `ProjectEditDetailForms.swift:800-816` | 保存草稿 + 下一步 | MP: 下一步 → 票务设置, then 预览 → 完成 publishes. Native: 下一步 opens a 检查路线 sheet with 取消 / 提交 |
| `fabu/topic-detail-sheet.wxml` | `ProjectCategoryPicker`, `AccountPublishR10Mounts`, `ProjectEditThemeRulesSection`, `PublishingManagementViews`, `ProjectEditCompletionRulesForm` | Remaining rows and their order; rules rows | 选择类别 → 选择分类; 上传 3:4 / 上传 16:9 → 从相册选择 / 更换; extra 主题图片 section; 伏笔 one → up to 8 with other labels; 归零后 row → separate section; extra 玩法规则 header; 主题通关奖励 sheet → inline 主题奖励与自玩票 fields; 通关条件 switch → picker; 发布到创意广场 → 同步到创意广场 under a header; 归属俱乐部 selector missing; 清空本地草稿 moved to the ⋯ menu |
| `fabu/step3.wxml` 票务设置 | `ProjectEditDetailForms.swift:631-680`, `ProjectTeamConfigurationEditor.swift` | Section order | 商家招商 / 开放给商家承接 missing; 玩家组队 fields → one 主题组队设置 button, city only; ticket editor is a pushed 票种详情 with other labels, no 退款规则, 保存票种 or delete |
| `fabu` chapter sheet (`index.wxml:1191-1535`) | `ProjectEditDetailForms.swift:77-354`, `ProjectEditRichStoryForms.swift` | | 编辑故事流 / 编辑章节 are one pushed page 章节; 章节奖励, 完成要求, 章末配给, 章末消耗, 互斥选项, 开场 / 结尾视频, 背包, 途中彩蛋, 商家承接, 删除章节 not found; 设为结局 → 章节角色; 章节音频 → 章节旁白; extra 剧情规则 |
| `fabu` node sheet (`index.wxml:951-1068`) | `ProjectEditDetailForms.swift:488-618` | | 新建节点 / 编辑节点 with 取消 / 完成 → 节点详情 with 保存到本机; extra 地址, 地点时长, 地点图片链接, 营业时间记录, 节点NPC; no 玩法 switch or 删除节点; 下一站 → 结果去向 |
| `publish/template-intro` | `TemplateAuthoringIntroExperience.swift` | Copy (把你玩过的一段路 / 做成别人也能走的玩法 / 开始创建) | MP opens the editor directly; native has an extra naming step (`TemplateAuthoringView.swift:584-597`) |
| `publish/temp` | `TemplateAuthoringView.swift`, `TemplateAuthoringDetailForms.swift`, `TemplateAuthoringMetadataSelectors.swift` | Order 玩法 → 参与方式 → 玩法设置 → 结果反馈 → 玩法规则 → cover and name → 模板信息 → 高级设置; rule-step copy; title 编辑玩法模板 | 选择玩法 / 更换 / 移除 → 开启 toggle; extra 高级玩法设置 link; 剧情故事 module moved into 高级设置; 模板信息 has extra 人数, 时长, 难度, 发布时同步公共模板库 and 选择 for 添加类别; 互动工具 list → 玩法模块 link; extra 发布前需完善; bottom bar 保存草稿 · 查看预览 · 发布玩法 → 预览 plus ⋯ 保存到本机 |
| `publish/activity` | `PublishingModesViews.swift`, `ActivityPublishingWizardView.swift` | Steps 基本信息 · 活动内容 · 票务与合作; field order; 取消 / 上一步 / 下一步 | 发布 → 检查并发布 with a review sheet; 票面价格 → 票面价格（免费填 0）; 选择活动地点 → 选择地点; extra 保存到本机 / 恢复已保存草稿 |

Not compared: cast, d20, look, initial-state and 结果卡 sub-sheets, block-level story-flow copy, the per-game 玩法设置 cards and 结果反馈 detail.

## 5. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS; baseline lowered with `--update` |
| `python3 tools/check_design_consistency.py` | PASS |
| `python3 tools/check_scaffold.py` | PASS |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| All 889 `Tests/ContractChecks/test_*.py`, before and after | 41 files fail on the base; the same 41 fail after. No new failure. |
| `tools.tests.test_current_ci`, `test_current_native`, `test_export_current_ui_audit` | OK |
| Bracket balance of the 100 changed Swift files against the base | equal |
| Swift build, unit tests, UI tests, screenshots | Not run (no macOS / Xcode here) |

Contract checks updated because they pinned the old style strings or a source hash (style-only changes): `test_activity_publishing_wizard` (QUICK / SUFFIX hashes), `test_merchant_template_field_review`, `test_project_edit_review_availability`, `test_publishing_ai_prompt_suggestions`, `test_template_metadata_presentation_host`, `test_template_story_image_removal`, `test_template_venue_selection`, `test_workshop_paid_reentry_closure`, `test_template_author_exit_guard`.

## 6. Not done / open

| Item | Why |
|---|---|
| Swift compile, UI tests, screenshots of the DEBUG fixtures (`PublishDesignFixtures`, `MerchantConsoleFixtures`, `ParityShots*`) | No compiler here. No view initialiser or fixture changed, so the fixtures should still render; unverified. |
| 32 remaining system `.confirmationDialog` / `.alert` in the lane's files | Left as system dialogs. Several sit on a row button, use `presenting:` items or have three or more actions, and UI tests query `app.alerts` / `app.sheets` in merchant flows (`MerchantStoreFieldFlowTests`, `MerchantTemplateRuleStepsFlowTests`). They need a compiler and a UI run. |
| `App/WorkshopPaidInstalledTextView.swift` raw `.sheet(item:)` | Kept: `test_workshop_protected_text_lifecycle` pins the file hash. |
| `CYPillButton` / `CYPillButtonStyle` call sites (109 in the lane) | They already draw through the one DS implementation. Renaming them to `CYButton` is a rename only and was not done. Compact ones are still M until v2. |
| `ContentUnavailableView` states (98 in the lane) | Kept as the system state view with DS action buttons; not replaced by `CYEmptyState` / `CYErrorState`. |
| Form / List layouts of the editor | Kept as native `Form` / `List`; rows and section headers were not rebuilt on `CYRow` / `CYSectionHeader`. |
| Files with "Merchant" or "Editor" in the name that belong to other lanes | Not touched, still have lint hits: `ClubMerchantDiscoveryView`, `NearbyMerchantView`, `ClubSeriesScheduleEditor`, `ProfilePreferenceRemovalEditor`, `ClubAndTeamCoopGovernanceSectionView`, `IMCoopInviteStripView`. |
| Editor light or dark | Dark with the player window. Owner call if the editor should be a light island (same open item as ds-core). |

## 7. Section 6 of the spec (owner verdicts, 2026-12-01), second run

`origin/parity/g11-ds` had no `feat(ds): G11 设计系统 v2` commit when this run ended (head still `74c868fba`), so nothing was merged. What could be applied on the v1 API was applied; the rest waits for v2.

| Rule (§6) | Done in this lane | Waits for v2 |
|---|---|---|
| 1. One button size, 52 pt, full width or equal-width pair | 154 `.m` buttons → `.cy(kind, .l)`; lane now has 196 L buttons and no M. Inline destructive row actions (8) are red text (`.plain` + `CYDS.Tone.danger`); two small inline retries are text links | The 31 text links use `.cy(.text, .s, fullWidth: false)`: v1 draws them in the text colour, not blue. Top-right grey pills. 109 `CYPillButton` sites follow whatever v2 does to that type |
| 3. Floating page primary | Project editor (保存草稿 + 下一步 / 提交草稿), quick publish (继续编辑) and the activity wizard bar moved from the system bottom toolbar to `.cyPinnedPrimary { }` | v1 `cyPinnedPrimary` still draws the page-colour bar behind the buttons. Template editor bar (保存草稿 · 预览 · 发布, conditional toolbar) and the merchant decor bar are still system bottom toolbars |
| 4. Floating inset sheets, no ✕ | Lane sheets go through `cySheet` / `CYSheet` | The sheet surface itself, and removing ✕ / close buttons inside lane sheets |
| 5. Chips with icons | Result-card category tabs are `CYFilterChip` with a `tag` icon; AI prompt chips keep their sparkles icon as S pills | `EditorToolChip` (takes a `Text` title, no icon) is still an S pill without an icon |
| 9. Merchant tab bar, capsule style, light | Not started | `CYDomainTabBar` is design-system code |
| 2, 6, 7, 8 (glass, photo-card blur, play surfaces, PAPER / SURVIVAL) | Not in this lane's files | |

Contract checks re-pinned in this run (style / chrome only): `test_activity_publishing_wizard`, `test_global_chrome_domain_contract` (project editor bar is `.cyPinnedPrimary`), `test_project_edit_review_availability`, `test_publishing_ai_prompt_suggestions`. All 889 checks: the same 41 fail as on the base, no new failure.

STATUS: PARTIAL, NOT COMPILED - done: 0 G11 lint hits in the lane (was 326 in 100 files); one button size in the lane; three editor bottom bars on the pinned-primary template; four destructive confirms and 17 sheets on DS pop-ups; Python gates, CI ledger and contract checks pass with no new failure. Not done: design-system v2 was not on `parity/g11-ds`, so it is not merged and blue links, floating sheets without ✕, the floating bar background and the merchant capsule tab bar are not applied; the editor still differs from the mini-program editor in fields, copy and flow (section 4); rows, headers and states are not rebuilt on DS components; 32 system dialogs and two system bottom toolbars remain. Unverified: Swift compile, UI tests and screenshots.
