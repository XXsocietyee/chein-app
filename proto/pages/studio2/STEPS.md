# studio2 — the theme-studio (主题工作室) author journey

This replaces the rejected H1–H10 studio pages (`proto/studio-1221`). None of their structure or styling is reused.
The journey is **write → place → test → publish** and has 5 screens. The steps below follow the owner's required order.
Mobbin was not reachable from the build environment (HTTP 403), so the reference structures come from the descriptions in the brief.

| screen | page id | states |
|---|---|---|
| 我的作品 | `studio2-works` | normal, empty |
| 故事编辑器 | `studio2-editor` | writing, empty, format, insert, normal (keyboard down) |
| 选地点 | `studio2-place` | normal, searching |
| 试玩 | `studio2-test` | normal (puzzle), gate (before arrival) |
| 发布主题 | `studio2-publish` | normal, submitted |
| storyboard | `studio2-storyboard` | normal (review only) |

Shared kit: `pages/studio2/00-kit.js` (`P.s2`). Renders: `review-shots/studio2/`.

## Step 1 · Structure (reference → layout regions, hierarchy, primary)

**我的作品**: Apple Notes + Granola, with the mini-program's 我的项目 (B43).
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

**发布主题**: the mini-program's 发布主题 (B48), shown as a sheet over the document.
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
