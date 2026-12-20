# UI/UX retrospective — what went wrong, and the rules that follow (12-20)

## What went wrong (rounds 12-05 → 12-20)

| # | Mistake | Effect |
|---|---|---|
| 1 | The visual standard changed six times: copy the mini-program → native components → NRC/Strava → "HTML is flow only, design natively" → "HTML is the only visual spec". Each round I rewrote the standard instead of keeping one. | Lanes rebuilt the same screens in opposite directions; the owner redesigned in HTML and then saw it ignored. |
| 2 | Briefs said "use system List/Form" (NATIVE-RULES); agents read it as "replace the look". | PR #507 pilot screens became plain iOS lists with no design. |
| 3 | Passes were scoped to the pages the owner named. | "You only fixed what I named"; untouched pages kept the old style. |
| 4 | "Done" meant "compiles". Nobody compared the running screen with the reference before the owner did. Cloud routines cannot see a render at all. | The owner became the QA; ~200 pt gaps, floating buttons and missing rows reached him (U1 topic detail). |
| 5 | Agents designed from scratch: explanatory sentences, cramped layouts, invented components, instead of the owner's references and component sites. | "Amateur", "no creativity", "not my reference sites". |
| 6 | Many lanes edited the shared design kit in parallel. | A second club palette; duplicate `CheinStamp`/`CheinSeal`; five UI branches now conflict and u7 doesn't compile. |
| 7 | Only 15 reference images exist for a prototype with many more screens; lanes were told to "render the rest yourself" and didn't. | Most screens have no target to be judged against. |
| 8 | Screenshots were taken mid-transition or with sample data, then judged. | False passes and false failures. |

## Rules from now on

1. **One spec, frozen.** The approved HTML (proto/integrated-1218) is the only visual spec. Native = structure and
   behaviour. Nobody changes direction except the owner, in writing.
2. **A reference for every screen before work starts.** Render every prototype screen at 402×874@2x into
   handoff/parity-ref-1220/. No reference, no task.
3. **Done = the side-by-side matches.** Native simulator screenshot (live TEST data, settled, same state) next to the
   reference, element checklist: present / order / size ±4 pt / colour token / image. I judge it before the owner sees it.
   A green compile is a prerequisite, never the finish.
4. **Sweep, don't patch.** Every pass covers every screen in its group, with an inventory row per screen; the owner's
   named issues are examples of a class, so fix the class everywhere.
5. **References over invention.** Component look from the prototype first, then the owner's sites (inspora, boardui,
   kobra, uiarc, evilcharts, transitions.dev, beui, affectui, bencho) and Revolut/Telegram behaviour. Labels, not sentences.
6. **One owner for the design kit.** CheinDesign tokens and kits belong to U10; other lanes only add, never redefine.
   Integrate all UI branches into one build at least daily so drift shows up in hours, not days.
7. **Fixed checklist on every screen:** one palette app-wide; player side dark, merchant side light, never system
   appearance; 16 pt side margins, equal columns, consistent radii; sheet Close/Cancel leading; no back button at the
   bottom; game screen full-screen cover; no sample data outside #Preview; no "—" placeholders; haptics, no sounds.
8. **Shoot after it settles.** Screenshots only after transitions finish, with live data, same account state as the
   reference.
