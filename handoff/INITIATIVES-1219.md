# Parallel design initiatives (owner approved 12-19)

Binding for all: handoff/NATIVE-RULES.md (§0 hybrid model S/H/C, §1 rules, §4 checklist), handoff/DESIGN-STANDARD-1219.md
on proto/integrated-1218 (owner copy/spacing rules, component catalog §7). The WeChat mini-program (XXsocietyee/chengyin,
chengyinhub-xcx, read-only) is the working reference for behaviour and data. Repos are public: no secrets, no user data.
Target: Apple Design Awards, categories Innovation ("a novel use of Apple technologies that sets them apart in their
genre") and Delight and Fun ("memorable, engaging, and satisfying experiences enhanced by Apple technologies").
References: Telegram, Nike Run Club, Strava, Gentler Streak, Flighty, Crouton, Tide Guide, Moonlitt; owner component
sites affectui, boardui, kobra, uiarc, evilcharts, transitions.dev, beui, bencho, inspora.design.

## A · Design direction
One sentence thesis for 城瘾 (city game / city as a board), one signature element, and a visual system: Chinese + Latin
type scale on Apple text styles (PingFang / SF, optional display face for moments only), colour roles (light, dark, under
Liquid Glass, Increase Contrast), SF Symbols policy + custom symbol needs, illustration and photo style, motion language
(one spring family, zoom transitions, 4 signature moments: stamp earned, run finished, fog lifting, team joined).
Produce THREE distinct directions, each shown on the same 6 key screens (home, topic detail, play HUD, passport, team
status, settings) drawn as iOS 26 components (system bars, sheets, lists, glass only on controls) at 402×874 light and
dark. Critique each against the references and say which you recommend and why. Deliverable: proto page
`#/design-direction` on proto/integrated-1218 (registry kind new, pending) + handoff/DESIGN-DIRECTION-1219.md.

## B · Signature moments (native)
Build the 4 signature moments in SwiftUI on branch native/moments-1219 (from origin/native/launch-1217), behind the Debug
flag v4Review1219, as an isolated demo screen reachable from Settings (Debug only): stamp earned (badge drop + seal +
haptic), run finished (stats count-up, route draw, share), fog lifting (map tiles reveal), team joined (avatars fly into
the team card). Spring motion, interruptible, Reduce Motion fallback, sensoryFeedback, no sound. Record simulator videos.

## C · Structure cut
Inventory every page/route in the app (CheinUI/Sources/L* and App/), map each to the mini-program page it came from,
classify S/H/C, and propose a smaller sitemap: merge duplicates, drop pages players rarely need, flatten navigation to the
tab structure (max 5 tabs + search role). Deliverable: handoff/SITEMAP-PROPOSAL-1219.md with a table (page, route, source,
class, keep/merge/drop, reason) and a diagram of the proposed navigation; no code changes.

## D · Apple technologies
On branch native/apple-tech-1219 (from origin/native/launch-1217): (1) Live Activity + Dynamic Island for an active play
run (next stop, distance, elapsed time, team n/4; compact, minimal, expanded, Lock Screen), started/updated/ended from
the existing play session; (2) widgets: passport progress, city % lit, next event (small/medium, all rendering modes);
(3) App Intents + App Shortcuts: start roam, open my tickets, where is my team; Spotlight indexing of topics. Follow
HIG live-activities.md, widgets.md, app-shortcuts.md. Record simulator video of each.
