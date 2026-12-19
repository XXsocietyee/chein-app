# Lane: club loop + creator mini-templates (bets 3 and 5) — HTML prototype

Read `/Users/fanning/chein-lanes/briefs/FIVE-BETS-COMMON.md` first. Branch `proto/bets-clubs-creators`.

## Bet 3 — club loop
Extend existing club pages (find them in `proto/pages/**`; mini-program `pages/club/*` and memory: club views by role
per mini-program + 导演台). Add:
- **Event card / RSVP** that works as a landing page from a shared link (no install needed in the prototype state
  "opened from link"): cover, host club, time, place, who's going (faces), Going / Interested / Can't, add to calendar,
  post-event photo wall.
- **Subscribe to club calendar** (iOS calendar subscription / in-app follow), upcoming list.
- **Check-in at the meetup** (location check-in within radius) → "attended in person" stamp + leader medal levels.
- **常客 / Local Legend**: per station and per merchant, the player with most visits in a rolling 90 days; show on the
  station card with "you: 4 visits · legend: 9"; merchant can attach a perk.
- **Pick-up teams (搭子)**: "Find teammates" on a game: open teams of 2–5, join/leave, team dissolves after the game,
  verified-identity badge; safety copy.
References: BFF RSVPs https://mobbin.com/flows/513884ca-0fca-44f1-b7c8-c5e922b5d084 ; Apple Invites event settings
https://mobbin.com/flows/250161e5-3c33-4dc1-b732-3f3be4414b66 ; Givingli RSVP options
https://mobbin.com/flows/434ce89c-31b7-485e-882b-f31fd3f8c0c2 ; Partiful and Luma (web/app screenshots);
Strava Local Legend https://support.strava.com/en-us/articles/15401751-what-is-the-local-legend-achievement-on-strava ;
Pokémon GO Party Play https://pokemongohub.net/post/guide/go-hub-guide-to-party-play/ ;
Pokémon GO Campfire check-in rewards https://www.gonintendo.com/contents/42035 .

## Bet 5 — creator mini-templates + fork with credit
- **Mini template** (3–5 stops) publishable in about 10 minutes: pick stops on the map, each stop = question, photo
  task or scan; title, cover, difficulty; preview; publish (goes to review).
- **Walk-to-record**: record a walk, drop stops along it, turn it into a mini template.
- **Fork to my city**: on any published template "Use this template" → copy with original author credited; template
  card shows "based on @author" chain and "running in N cities".
- **Creator page**: my templates, plays, completions, cities, forks.
References: komoot creating a route https://mobbin.com/flows/73ddca56-204c-406f-ad27-38716956e9fb ; AllTrails custom
route https://mobbin.com/flows/b354a087-7aab-465e-ba9d-e9e4647c459d ; Placify adding a route
https://mobbin.com/flows/456e401c-4e86-4e17-8ffa-182c4dd59c26 ; Geocaching Adventure Lab builder
https://adventurelab.org/ ; Pokémon GO Routes https://pokemongo.com/routes ; Mario Maker course codes / Roblox
templates (fork + credit pattern).
Keep the existing full publish editor (玩法模板) as the advanced path; mini template is the quick path.

Report: `handoff/BET-CLUBS-CREATORS-REPORT.md`. Port: 8852.
