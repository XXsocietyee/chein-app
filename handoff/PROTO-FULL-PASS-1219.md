# Prototype full pass 12-19 (owner round 4) — every page, not only the named ones

Owner feedback (12-19, after reviewing owner-1219d/e):
1. "The team invitation should appear as a pop-up; there shouldn't be an invite button on the page itself."
2. "It looks like you only addressed the specific points I mentioned. Many components still retain their original style,
   lacking design and creativity, and don't reflect the references from the sites I sent."
3. "There's no back — every page just redirects to the home screen. Navigation must follow proper page logic. I need to
   see exactly where each screen fits in the app, how the user navigates between them, and where each is accessed from."
4. "Do these pages align with the style and guidelines we discussed?"

Binding inputs (read all before editing): handoff/NATIVE-RULES.md (§0 S/H/C, §1, §2 pattern map, §4 checklist; owner
override: player side always DARK, merchant side always LIGHT), handoff/DESIGN-STANDARD-1219.md (§1–§7, §7 component
catalog: affectui, boardui, kobra, uiarc, evilcharts, transitions.dev, beui, bencho, inspora), handoff/OWNER-DECISIONS-1219.md,
handoff/DESIGN-DIRECTION-1219.md (use direction **A 朱印** as the working direction — tokens, type, motion — for every page
you touch; dark for player pages), handoff/SITEMAP-PROPOSAL-1219.md if present on origin/docs/sitemap-1219.

## Navigation lane (N) — proto.js core + flow map
- Every page has a real parent. Opening any review link (#/<id>?state=…) must build the real stack: e.g. team-detail opens
  as 首页/俱乐部 → 俱乐部详情 → 队伍 → team-detail, so the system back returns to the actual parent, never to home unless
  the page is a tab root. Define each page's parent chain in one table (P.parents) and use it for deep links and back.
- Sheets/pop-ups open over their real presenting page (the parent is visible behind), never as a standalone page.
- New page `#/flow-map`: the app sitemap — tabs as columns, every page as a node under its entry, arrows for push / sheet /
  full-screen, entry points labelled ("from notification", "from map pin", "from club detail ⋯"). Each node is clickable
  and plays the path (pushes the real stack step by step). Add per-feature flows: join team by invitation, send invitation,
  sign up and play, publish post, publish topic/template, club director live board, merchant invitation, roam, passport.
- Whats-new and registry links use the flow path, not bare ids.

## Team invitation (I)
- Received invitation = a sheet (C/D) over the context it arrives in: from a push/notification banner, from a message in
  chat, from a map pin on roam, from 我的队伍. Remove the standalone team-invites page as a destination and remove any
  "邀请" button that sits in page content; sending invitations starts from the team's own toolbar (team detail ⋯ or
  "+" in the toolbar) and runs in a sheet.

## Full restyle lanes (R1–R5) — EVERY page in your group, every state
For each page: classify S/H/C; rebuild every part from its §7 source component and NATIVE-RULES §2 iOS equivalent
(system nav bar with large/inline title, back top-left, Close in the leading cancellation position, inset-grouped lists,
segmented controls, glass only on the functional layer, text styles only), apply direction A tokens, remove explanatory
copy (labels not explanations), roomy NRC/Strava spacing, aligned badges, entities tappable, real content. Creativity goes
into content, imagery, signature moments and motion — not into hand-made controls. Record a before/after table with the
Source column for every page in your group and screenshots (402×874, player dark / merchant light, zh + en).

Groups (touch only these folders; pull --rebase before every push; never edit proto.js except lane N):
- R1: pages/home-search, pages/onboarding, pages/core (except proto.js), pages/widgets
- R2: pages/topic-template, pages/ticketing-a, pages/ticketing-b
- R3: pages/clubs-a, pages/clubs-b, pages/zz-bets-clubs, pages/channel
- R4: pages/gameplay, pages/roam-journey, pages/scan-collectible
- R5: pages/member, pages/bets-passport, pages/impact

Checks: node vm.Script on edited JS; Playwright every page/state at 402×874 zh + en: 0 errors, no horizontal scroll, last
element reachable, back from every pushed page lands on its parent (not home); look at the screenshots and judge them
against Telegram, NRC, Strava and the §7 sources before committing. Report section owner-1219f-<lane> in
handoff/PROTO-INTEGRATED-1218-REPORT.md and rows in whats-new state owner-1219f.
