# Grok native wave 2 (2026-12-17): port the audit additions from the HTML into the native app

The mini-program audit lanes added missing states, pop-ups and operations (and a few pages) to the HTML prototype.
Each lane wrote a table: `handoff/AUDIT-G1.md` … `AUDIT-G7.md` (G6 is merchant/coop = report only, skip), plus
`handoff/GROK-CLUB-ROLES-REPORT.md` (already ported natively by N2) and navigation round 2
(`handoff/GROK-GAME-NAV-REPORT.md` "Round 2": turn-by-turn inside the game's pop-up map window; story auto-opens it;
City Monopoly has it; City Fog has none).

Your job: for every row whose `now` is covered/added in YOUR lane's audit files, make the native page match the HTML
(new `CheinPageSpec` states, sheets / dialogs / action sheets wired from the real buttons, new pages if the HTML
added one). Same rules as `handoff/GROK-NATIVE.md` (CheinDesign frozen, lane folders, CheinCopy zh+en, owner rules,
no production writes; live providers only through existing Core services).

Build: `/Volumes/iOS_Dev_Drive/chein-build/xb.sh <your checkout> <log>` — builds are serialized with a lock across
lanes (another lane may be building: just wait, don't kill it). Build until green, commit (end messages with
`Co-Authored-By: Grok <noreply@x.ai>`), and write `handoff/GROK-NW2-<lane>-REPORT.md` (page | states/pop-ups ported |
not ported + why).

| lane | audits | native lanes (CheinUI/Sources) |
|---|---|---|
| NA | AUDIT-G1 (home, search, square, topic, template detail, activity), AUDIT-G3 (publish, publishkit, subpackageA/B) | L01Frame, L02Discover, L06Messages, L17Topics, L18Publish (and L07Discord if channel rows) |
| NB | AUDIT-G2 (play, roam, journey, pass, P3, tools) + navigation round 2 (in-window turn-by-turn, Dynamic Island next maneuver, story auto-open, Monopoly yes, Fog no) | L03RoamLive, L04Passport, L05Journey, L19Games, L20Play |
| NC | AUDIT-G4 (subpackageMember), AUDIT-G5 (profile & settings), AUDIT-G7 (club pages other than detail roles) | L08Clubs, L09ClubOffice, L10Teams, L11Checkout, L12Passes, L13Orders, L14Wallet, L15Account, L16Growth |
