# Round 5: the last three pages drawn again

`AGENT-RULES.md` applies in full, and so do these parts of `R2-RULES.md` (*Check for existing code first*, *Server*), `R3-RULES.md` (*Look of the kit*, *Entries only the page itself can prove*) and `R4-RULES.md` (*These pages exist already*, *The look*, *Push early*).
Where this file and the drawing differ, this file is newer.

## Spec
`r5-phones.html` in this folder: nine phones in three sections, every phone can be operated, the script can be ported. Names, numbers and dates in it are samples.

| Feature | Section | Page id | HTML file (new) | Native place, file prefix |
|---|---|---|---|---|
| My city collection | #co | sc-collection | proto/pages/scan-collectible/zzzzzz-sc-collection.js | L21Collect, `L21Cabinet*` |
| Club calendar | #cd | club-calendar | proto/pages/zz-bets-clubs/zzz-club-calendar.js | L08Clubs, `ClubDates*` |
| Find teammates | #tm | pickup-teams | proto/pages/zz-bets-clubs/zzz-pickup-teams.js | L10Teams, `L10Tables*` |

Branches: HTML `proto/ui2-<sc-collection, club-calendar, pickup-teams>-1222` from `proto/integrated-1218` with a draft PR into `proto/integrated-1218`; native `ui/<same name>-1222` from `ui/preview-1220` with a draft PR into `ui/preview-1220`. The new HTML file loads after the old ones and registers the same page id again; every old state id must still open. Do not commit `manifest.js`. Read this folder from the specs branch, do not merge that branch into yours.

## One rule for all three pages
**Only what is certain has colour.** Black and white means: not found, not answered, not accepted. The same thing is always said in words too, and VoiceOver reads the words. Nothing turns to colour before the server's answer.

## Look
- Black ground, white and grey type. Photos, collected objects and faces keep their own colours. No red, no green dots, no gold or silver, no rarity chips.
- The big object, the big date numbers and the round tables are pictures: they are hidden from VoiceOver, and the button around them has the full sentence. The text beside them follows Dynamic Type; at the accessibility sizes the text goes under the picture and nothing is cut.
- Touch targets at least 44 by 44, also where the drawing is smaller.
- Reduce Motion: crossfades instead of moving, turning and zooming.
- Use the kit for buttons, sheets, switches and lists. Sheets, menus, alerts, the keyboard and the calendar are the system's.

## Server facts
Repository https://github.com/XXsocietyee/chengyin (public). Never call a server. A value the server does not send is not shown and not guessed; a missing route means the control is not there.
- Collection: `docs/api/collectibles.md` on branch `feature/collectible-items` (PR 425), switch `collectibles` (off). The list gives found items first, then the rest, `districts` with `total` and `found`, and the cities. An item not found yet has a small picture that is drawn as a silhouette. A hidden item has no name, no picture and no shop, only `hint`. The 3D model comes from the item view and only for something found.
- Club calendar: `POST /api/club/calendar/sessions` for one month. There is no calendar feed, so the app cannot subscribe to anything.
- Teams: `/api/team/nearby`, `/apply`, `/withdraw`, `/my-applications`, `/applications`, `/handle`, `/join`, `/info`, `/my`, `/quit`, `/disband`, `/report`. Joining a public team is a request; the leader decides. A nearby team has a title, the leader's name, the number of people, the size and the distance. It has no faces, no tags and no verified mark.
