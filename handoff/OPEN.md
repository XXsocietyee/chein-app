# Still open after proto v36

Page behaviour in this repo is `proto/` at `7200c1789` (proto v36). The desktop handoff docs were extracted at v35; where they disagree, follow `proto/` and `docs/03-Owner-Decisions.md`. Later numbered owner decisions override earlier ones.

These items were still open when the fix pass stopped. Build the corrected behaviour in the lane that owns the page. Do not edit `proto/`.

- 18 English strings still truncate. In your pages, English must wrap or fit. Do not clip a word with a one-line ellipsis.
- `legal`: one sentence is still wrong. Read `proto/pages/member/settings.js` and write the sentence the prototype shows after v36.
- `theme-editor`: sample text is still placeholder-like. Match the prototype render.
- Club forms (`club-apply`, `club-create`, `club-edit`): a toast still fires after leaving the form. Leaving the page must not toast.
- `template-detail`: icons are still emoji-style. Use the same monochrome line icons as the rest of the app.

v36 already fixed, and every lane must keep these:

- A tap reports the outcome ("已复制链接", "已保存到相册"), never the button's own name. 分享 opens the share sheet.
- Swipe-to-delete offers 4 seconds of undo.
- Delete and refund from a long-press menu ask for confirmation first. 频道设置 and 举报 in those menus open their pages.
- A form sheet's ✓ stays dim until the form is complete. An early tap says what is missing.
- Back and other small controls are at least 44 pt. The game back button is top-left.
- Haptics go through `CheinHaptic` only. The seal stamp uses `heavy` (mapped from the prototype's heavy tap). No UI sounds.
- Disabled actions such as "报名已截止" are really disabled, with the reason underneath.
- Filter chips filter. No blue text buttons. Primary buttons are white.
- Brand is 城瘾 / Chein. Never 城印.
