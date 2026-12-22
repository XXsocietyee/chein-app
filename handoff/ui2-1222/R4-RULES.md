# Round 4: three pages drawn again

`AGENT-RULES.md` applies in full, and so do these parts of `R2-RULES.md` (*Check for existing code first*, *Server*) and `R3-RULES.md` (*Look of the kit*, *Entries only the page itself can prove*).
Where this file and the drawing differ, this file is newer.

## Spec
`r4-phones.html` in this folder: nine phones in three sections. Open it in a browser; every phone can be operated and the script can be ported. Names and numbers in it are samples.

| Feature | Section | Page ids it replaces | New HTML file | Native module, file prefix |
|---|---|---|---|---|
| Invitation and arrival | #ev | club-event, and the player states of meetup-checkin | proto/pages/zz-bets-clubs/zzz-club-event.js | L08Clubs, `ClubArrival*` |
| Find it in the shop | #fd | sc-find, sc-item | proto/pages/scan-collectible/zzzzz-sc-find.js | L21Collect, `L21Shop*` |
| The shop makes one | #mk | sc-make | proto/pages/scan-collectible/zzzzz-sc-make.js | L21Collect, `L21Studio*` |

Branches: HTML `proto/ui2-<club-event, sc-find, sc-make>-1222` from `proto/integrated-1218` with a draft PR into `proto/integrated-1218`; native `ui/<same name>-1222` from `ui/preview-1220` with a draft PR into `ui/preview-1220`. Read this folder from the specs branch, do not merge that branch into yours. Do not commit `manifest.js`.

**These pages exist already.** In HTML your new file loads after the old ones and registers the same page id again. In the folder scan-collectible later files also patch earlier ones, so check the final result in the browser. Every old state id must still open and show the new look. In native you put the new views in new files and make the smallest possible change in the old page file so that it shows them. Keep the page id, the public type, the params, the data loading and every working rule. Remove only code nothing else uses. Two agents work in L21Collect: the change in `L21Find.swift`, `L21Player.swift` belongs to sc-find, the change in `L21Make.swift` to sc-make; nobody edits `L21Data.swift`, `L21Kit.swift` or `L21Root.swift` (put a needed line under `## Shared entries`).

## The look
Black, white and grey. Photos and the collected object keep their own colours. No red seal, no paper or cream, no bronze, silver and gold medal row, no perforated stamp edge.

## Facts from the server drafts (both switched off by default, not on a server yet)
Repository https://github.com/XXsocietyee/chengyin (public). Never call a server.
- Arrival: `docs/api/club-loop-checkin.md` on the branch of PR 426, switch `clubMeetupCheckin`. Player: `POST /api/club/lead/checkin` with the position once, from 30 minutes before the start until the end, within 200 m; the position is not stored. No signal: `POST /api/club/lead/checkin/code` with the leader's six characters. Both answers carry the time and "第 N 次", so the page shows them only from the answer.
- Collectibles: `docs/api/collectibles.md` on branch `feature/collectible-items` (PR 425), switch `collectibles`.
- With the switch off or unknown: the invitation shows no stamp at all, and the collectible pages show one honest "not open yet" with a way back.

## Six characters
The code field is one system text field with the system keyboard (`.textContentType(.oneTimeCode)` off, ASCII, capitals), drawn as six cells. The keys in the drawing only stand in for the system keyboard. Spaces and dashes are ignored, paste works, VoiceOver reads one field.

## Push early
Push the branch after the first file and after every step. A session can stop at any time.
