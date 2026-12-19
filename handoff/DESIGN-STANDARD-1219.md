# Design standard (owner review 12-19, round 3) — binding for every page

The owner rejected the current prototype's craft: "copy lacks a professional tone, purely explanatory text; layouts too
cramped; data tables, presentation and details not well executed; pages feel like isolated screens". Reference bar:
**Nike Run Club and Strava**. Every page you touch must meet all rules below.

## 1. Copy
- Labels, not explanations. Short titles ("队伍状态", not "队伍与答题 · 每队状态、地图上的位置、每站的答题记录").
- No paragraph of grey rules under sections. At most one short secondary line (≤ 18 Chinese characters) when the user
  needs it to act; put policy/legal text behind an ⓘ or a "规则" row, never inline.
- No "（原型）", "演示", "模拟" text in normal states. No developer words (状态, 字段, 接口, 原型).
- Tone: confident and brief, like NRC ("加入挑战", "还剩 4 天"). English sentence case, short.

## 2. Space and type (NRC / Strava)
- Side margin 20 pt; section spacing 28–32 pt; two-line rows ≥ 56 pt (list rows 64–72 pt); card padding 16–20 pt.
- One focal element per screen: a big number or a hero (map, cover, inviter). Large bold numbers for stats.
- Stats as a 2–3 column grid of value + label (NRC activity detail), never a bordered table. Progress = one bar or ring,
  not a matrix of dots, unless the matrix is the page's purpose (then ≤ 8 columns, aligned, sticky first column).
- Badges / pills / icons in a row: same size, baseline-aligned. Status = small coloured dot + word.
- Max two text sizes per card. No 11 px text except captions.

## 3. Presentation (A–F stays, plus these rules)
- Close × is ALWAYS top-right of a modal/sheet, same position everywhere. Back chevron ALWAYS top-left of a pushed page.
  Never a back or "上一步" button at the bottom or inside content.
- A full-screen overlay is E (fullScreenCover) with × top-right. A quick decision is a C/D sheet or a centred card, not a
  separate page.
- Multi-step flows inside a sheet advance in place, with a top-left back chevron on step 2+; no step-pill row.
- Context is never lost: the user can always return to where they came from (notification → sheet → back to the list or
  map). Entities are tappable everywhere they appear (club → club detail, person → profile, stop → stop detail,
  merchant → merchant detail).

## 4. Specific redesigns required now
- **队伍状态** (was club-live-board 队伍与答题), merchant/director dashboard. Title "队伍状态". One vertical list of team
  cards: team name, member avatars, current stop "第 4 站 · 苏河湾", progress bar n/8, elapsed time, status dot. No tabs.
  Tap a card → E full-screen modal (× top-right): map on top with each member's position (Uber Eats tracking / NRC map
  style), members (avatar, name, role, "3 分钟前 · 位置"), then progress per stop with each member's answer collapsed
  under its stop.
- **组队邀请** (received). From a notification or the map → C/D sheet or centred card, never a page. Looks like an
  invitation: inviter's avatar large at top + name + "邀请你加入"; the club (tappable → club detail); team/topic cover;
  chapter/session; date-time; member avatars n/4; the inviter's personal message as a quote bubble. Primary "加入" (white),
  secondary "婉拒". Expiry as a small caption. References: Runbuds "Let's run" invite, Finch goal-buddy invite (FROM +
  message bubble), Discord server invite card, ChatGPT "Alex invited you" sheet.
- **发出邀请** (team leader / club). Pick people (search + suggested, Strava find-friends style), pick chapter/session,
  optional personal message (≤ 50 chars), preview of what the invitee sees, send. The inviter can open an invitee's
  profile (avatar, name, plays, clubs) before sending. Sent invites list with 待回复 / 已加入 / 已婉拒 / 已过期 and 撤回.
- **邀请商家** (director → merchant). Merchant card with photo, name, rating/distance (tappable → merchant detail), choose
  stop/chapter, terms as 2–3 key-value rows (not a paragraph), personal message field, send. No step pills, no bottom
  "上一步"; × top-right; back chevron top-left inside the sheet on step 2+.
- **我的模板 and every list page**: more air (rows 64–72 pt, 20 pt margins), status as dot + word, one-line subtitle only.

## 5. Process
1. For each page, list the references used (NRC, Strava and those named above) in the report before editing.
2. Rebuild to the rules; remove explanatory text; screenshot at 402×874 zh + en and judge against NRC/Strava.
3. Audit every other page against §1–§3 and fix copy, spacing, × position, bottom back buttons, step pills, dead-end
   pages, non-tappable entities and misaligned badges. Record a before/after table.

## 6. Component and motion references from the owner (12-19)
Before designing a component, browse these for the best pattern, then adapt it to iOS (A–F, SF type, system materials):
inspora.design (motion clips), boardui.com (dashboard components — use for 队伍状态), kobra.systems, uiarc.dev,
affectui.com, bencho.dev (UI components), evilcharts.com (charts — use for progress and stats), transitions.dev and
beui.dev (transitions / animated components — use for sheet, card-expand and invite reveal motion). If a site cannot be
reached from your environment, say so in the report and use NRC/Strava instead; never copy code or assets, only patterns.
