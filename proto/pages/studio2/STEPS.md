# studio2 — the theme-studio (主题工作室) author journey

This replaces the rejected H1–H10 studio pages (`proto/studio-1221`). None of their structure or styling is reused.
The journey is **我的项目 → 发布主题 → write → place → test → 下一步**.

**Owner rule 12-22.** Pages that already exist in the mini-program are **optimised** from their current state: they keep their name, structure, sections and order. Pages that don't exist are built **reference-first** (an excellent reference structure → the components we need → our style). Each screen below is tagged with one of these.
Mobbin was not reachable from the build environment (HTTP 403), so the reference structures come from the descriptions in the brief.

| screen | page id | origin | states |
|---|---|---|---|
| 我的项目 | `studio2-works` | **xcx-existing → optimised** (B43 / B44) | normal, empty |
| 发布主题 | `studio2-publish` | **xcx-existing → optimised** (publish-fabu__new / __map, B48–B50) | normal, empty, map, check (下一步), submitted |
| 故事编辑器 | `studio2-editor` | **new → reference-first** | writing, empty, format, insert, normal (keyboard down) |
| 插入 | `studio2-editor` (insert) | **new → reference-first** | insert |
| 选地点 | `studio2-place` | **new → reference-first** | normal, searching |
| 试玩 | `studio2-test` | **new → reference-first** | normal (puzzle), gate (before arrival) |
| storyboard | `studio2-storyboard` | review only | normal |

## The two xcx-existing pages (optimised, not replaced)

**我的项目** (was "我的作品" in the first round; renamed back).
- Kept from the mini-program: the name 我的项目, the large title, the top tabs 主题 / 活动 / 模板 (plain underline tabs), and the card anatomy. A card has a thumbnail on the left, the title, the status at the top right (进行中, 审核中, 草稿, 报名中), a hairline, and the footer `3 报名 · 28 浏览`.
- Enhanced: the 主题 tab is grouped into 最近 / 已上架, the thumbnails are larger (84 pt) with real covers, the status has a colour dot, and each card says when it was last edited or listed. A bottom search field and a compose button were added; compose opens a new 发布主题. Each tab has an empty state with the mini-program art.

**发布主题** (was a sheet over the document in the first round; it is now the mini-program's page again).
- Kept, row for row and in order:
  - the large editable title with the `未命名主题` placeholder, and the `已存本机` pill;
  - the 主题详情 row (`* 还有 N 项未填`);
  - the 2-up tiles 模式 (城市定向 · 切换) and 票务 (票务设置 · `* 还有 N 项未填`);
  - the 角色 toggle row;
  - the 章节 section, with the empty state `还没有章节`;
  - the bottom bar: list / map toggle, 保存草稿, 下一步 →.
- Enhanced:
  - It uses the player-dark palette.
  - Each chapter is a row (number · title · first line · place) that **opens the new story editor**. Unfinished chapters show 未写完.
  - The 角色 row shows the cast faces.
  - The map toggle shows the chapters' places on the roam map.
  - 下一步 opens a **发布前检查** sheet. Each unfinished item jumps back to its row or chapter. 提交审核 shows the submitted state. This is an enhancement inside 下一步, not a new step.
- The editor's toolbar button is now 完成. It returns to 发布主题 instead of opening a publish sheet.

## Accent (red toned down)

- The puzzle block's left rule is now a 2 px neutral hairline. Only its small sparkle icon uses the mini-program's warm accent `#E9895F` (`--am`).
- The 谜题 insert tile uses a neutral tile with an `--am` icon, not a red tile.
- The caret is ink, and the `/` highlight is neutral.
- The preview dot and the `* 还有 N 项未填` marks use `--am`.
- No screen is red-dominant.

The step-by-step method below (structure → components → style) applies to the **new → reference-first** screens.

Shared kit: `pages/studio2/00-kit.js` (`P.s2`). Renders: `review-shots/studio2/`.

## Step 1 · Structure (reference → layout regions, hierarchy, primary)

**我的项目** *(xcx-existing → optimised; see above. First-round notes kept for history)*: Apple Notes + Granola, with the mini-program's 我的项目 (B43).
- Layout, top to bottom: a large title that collapses into the nav bar; content grouped by recency (最近 / 已上架); a bottom bar with a search field and a compose button.
- What matters most: the list of works. Each card shows a cover, the title, the first line of the story or a count, the status, and when it was last edited.
- There is one action, 新故事, in the bottom-right compose button. In the empty state it becomes the only full-width button.

**故事编辑器**: Craft / Notion / Bear for the flowing document, Substack for the header, Squarespace for the bar above the keyboard.
- Layout, top to bottom: a toolbar (Close · saved pill · 试玩 · 发布); one scrolling document; an accessory bar plus the keyboard.
- The document is what matters. Its title is the first line, and every 章节 is a heading.
- Places, puzzles (with answer and hints), photos and audio are inline blocks, not form fields.
- To insert something, type `/` (Notion) or tap ＋ on the accessory bar. Aa opens a format row (B / I / 章节 / 小标题 / 引用 / 列表), as in Squarespace.

**选地点**: Wolt / Lyft / Grab.
- The map fills the screen. Close and the search field float at the top, the centre pin shows the reach radius, and a short card sits at the bottom.
- The card shows the chapter, the place name, the address, the reach radius (30 / 50 / 100 米) and one primary button, 放在这里.
- The map is the existing roam map (`P.rj.map`), with no self-hosted tiles.

**试玩**: the real play screen.
- It uses the play look (`P.gp.lookClass`), the chapter text, and the real 文字作答 kit (`P.gp.kits.type`, F42).
- The preview chrome is a small capsule at the top (预览 · 不计分 · 第 2 章 ▾) and 回到编辑 at the bottom-left.
- In the gate state, the chapter waits for arrival and 模拟到达 skips the walk.

**发布主题** *(xcx-existing → optimised; superseded: it is now the mini-program page, not a sheet)*: the mini-program's 发布主题 (B48).
- It has the same rows as the mini-program: 主题详情 · 模式 · 票务设置 · 角色.
- Below them, 发布前检查 links back into the document (去写).
- There is one primary button, 提交审核, then the submitted state.

## Step 2 · Components

| screen | reused | new |
|---|---|---|
| 我的作品 | `.lt` large title, 我的项目 card cover + status colours, `glass-btn`, mini-program empty-state art | bottom search + compose bar |
| 编辑器 | mini-program 章节 / STORY_ADD vocabulary (段落 · 图片 · 音频 · 玩法 · 分割线), `fabu-*` icons, 草稿 · 已存本机 copy, `glass-btn`, `.btn.primary` | doc header bar, chapter heading, place chip, puzzle block (answer + hints), photo / audio blocks, accessory bar + format row, `/` insert menu |
| 选地点 | `P.rj.map`, `glass-btn`, `.btn.primary`, `ui.seg`, `ui.group` | centre pin + reach ring, place card |
| 试玩 | `P.gp.lookClass/lookStyle`, `P.gp.kits.type` (hints, submit, verdict) | preview overlay (capsule, jump, simulate arrival, back to edit) |
| 发布 | `ui.group/ui.cell` 发布主题 rows, `.btn.primary`, 审核 copy | 发布前检查 list |

All the new parts live in one kit file, `00-kit.js`. There are no styles per page.

## Step 3 · Our style & logic

- **Palette.** The player side uses direction A dark: paper `#15110D`, card `#231D17`, ink `#F2EBDF`.
  - The prominent button is cream, the same as the approved pages.
  - The warm accent `#FF6F61` appears only on the puzzle rule, the caret and the preview dot.
  - Places use jade `#5FC2A4`. Warnings use gold.
  - No screen is red-dominant.
- **Layout.** Margins are 16 pt. Close and Cancel are always leading. There are no UI sounds.
- **Headers.** Each screen type gets its own header (as Revolut varies its headers by page type):
  - 我的作品: a large title that collapses, because this is a library.
  - 编辑器: a toolbar only, with no title, for focused writing.
  - 选地点: full-bleed, with floating buttons, because the map is the content.
  - 试玩: the play screen's own chrome, because a preview must match what the player sees.
  - 发布 and 插入: a sheet with a grabber and a leading Close, because both are one step that returns to the document.
- **Logic.**
  - An answer is masked until the author taps the eye.
  - The place chip opens the map, and 放在这里 returns to the document.
  - 试玩 opens at the chapter being edited.
  - 发布前检查 sends the author back to unfinished chapters.
  - Submitting shows the review state in place.
