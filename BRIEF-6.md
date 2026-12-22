# ui-1, small lanes after batch 6

The rules in `BRIEF.md` are binding, with the changes in `BRIEF-4.md`: every commit carries `[skip ci]`, the PR stays a draft with [WIP] in title and body, nothing is merged by the lane, no macOS CI, no screenshots in the repo or the PR. Push after every finished step, so that nothing is lost when a run stops.

## roam-continue: the tickets say 继续 while a city game is paused

**Why.** A city game can be paused in memory now (#696, #698). The TestFlight list in 关于 already says 继续. The two tickets on the 漫游 tab still look as if the game would start again.

**Base.** Branch `ui/new-ui1-roam-continue` from `origin/ui/batch-1222-b6`. It holds the tickets (#672) and the paused-game code. Draft PR into `ui/preview-1220`. First line of the body: `Merge after batch 6`.

**Files.** `CheinUI/Sources/L01Frame/L01RoamTickets.swift` and its tests, plus the one place that shows the tickets if the question needs a view there. Nothing else.

**What to build**

1. Observe `CheinPausedGame.shared` (CheinRoute). `CheinGamePause.continues("orienteering", paused:)` and `continues("monopoly", paused:)` decide the state; `orient-world` counts as orienteering, so do not compare page ids by hand.
2. While its game is paused, the ticket shows `CheinGamePause.continueLabel` (继续 / Continue) where its action or small label is now. The words 本地试玩 / Local game stay on the ticket (owner decision). No new colour, no badge, no dot, no animation that repeats. The ticket keeps its height, in Dynamic Type too.
3. A tap on another game's ticket asks first: `.modifier(CheinPausedGameSwitch(opening:lang:open:))` as in `L15Account/AboutScreen.swift`. `open` keeps today's call (`session.open(page, fromCard: true)`), so the zoom from the card stays.
4. Call `CheinPausedGame.shared.refresh()` when the tickets appear, so that a game of another account is not offered.
5. VoiceOver: the ticket's label or value says 继续 too, in both languages. The identifiers `roam.orienteering` and `roam.monopoly` stay.
6. The tickets stay hidden where they are hidden today (App Store build, `preview` off).

**Tests.** The ticket's text for: nothing paused, orienteering paused, `orient-world` paused, monopoly paused, city-fog paused. Put the choice of words in a pure function so that it can be tested without a view.

**The PR says** what is not compiled, and which one picture QA should take (a paused orienteering game, then the 漫游 tab).

## neutral-callsites (#732): one line in CheinDesign, 12-22 14:05 UTC

This changes the lane's earlier rule "never edit CheinDesign", for one point only. It is written by the UI lead ui-1 (a Claude session), who owns U10 (CheinDesign and the frame) in this wave; review asked for it on #732 at 13:56 UTC.

1. In `CheinUI/Sources/CheinDesign/CheinDefaultsKit.swift`, `cheinAccentTint()` also sets `.toggleStyle(.chein)`. Update its comment. The tint is white since #724, so a plain switch would show a white knob on a white track.
2. Add a small test that fails when that line is missing.
3. Say in the PR which switches QA should look at: one in a sheet and one in a menu, on the player side and on the merchant side.

Nothing else in CheinDesign changes in this lane.
