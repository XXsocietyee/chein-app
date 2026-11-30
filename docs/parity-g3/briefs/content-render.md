LANE G3-content-render — verify that the app renders the city-route content the way the mini-program does. Branch: parity/g3-content-render (from origin/ui/combined-r7). Doc: docs/parity-g3/content-render.md.

Context (2026-11-30): the city-route stories, chapters, puzzles and narration are being polished and will reach players through the DATABASE, via the existing APIs, with no new fields. The app gets the polish automatically ONLY IF it reads and renders the same fields the same way as the MP. Data model:
- cms_topic: look_json, cover, medal, endingQuote.
- cms_topic_chapter: description, plus `blocks` JSON (the story stream). Narrated blocks carry a `voice` field.
- cms_topic_node: stations, img_url, coords, business_time, description.
- cms_member_template: one puzzle per station; hint1/hint2, advanced_config_json (kit config, hintLadder, mistakeCooldownSec, hintChallenge, corridorBeats, …).
- Also theme_state_key and product_role.
- Media refs `media-asset:<id>` resolve via OSS (app_media_asset).
- /api/play/nodes merges journey_story_json and corridorBeats.

Checklist. For each item, trace the MP implementation (XXsocietyee/chengyin master chengyinhub-xcx; also check origin/feature/wave2-integrated-1130 for newer versions) and the app implementation (App/, Core/), then give a verdict SAME / DIFFERENT / MISSING with file:line on both sides:
1. Story block types text/line/cap/node; `node` blocks are NOT rendered.
2. Block `voice` playback with exactly two independent switches, 旁白 (voice) and 背景音乐 (all music); music ducks to 0.3 under voice.
3. corridorBeats walking sync (pages/play/utils/walking-sync.js).
4. The mistakeCooldownSec cooldown bar, and the hintChallenge shake / tap-to-charge across the 8 kits qa/sort/match/classify/barter/mixer/hangman/blindTaste.
5. The hint ladder (hint1/hint2/hintLadder).
6. Compass, photoCheck, branch, the qa.table evidence table, remoteFallbackImage.
7. The `[手写]` paragraph marker → handwriting style; the literal marker is never shown.
8. look_json styles STARDUST/PAPER/SURVIVAL/CYBER, plus map style, one font.
9. Finish screen: endingQuote + exhibits; enamel 3D medal (style="enamel").
10. media-asset:<id> resolution for images and audio; station img_url, business_time, coords.
11. Every other field of these tables that the MP reads and the app ignores (grep both sides for each JSON key).

Output: docs/parity-g3/content-render.md, with a table per item and, for every DIFFERENT/MISSING item, an exact fix spec (MP file:line, behaviour, values and copy, the app file and function to change). The G1 lanes are editing the game views right now, so this lane is READ-ONLY on App/Play*, App/PlayKit*, App/Roam*, App/Template*, App/Journey*. You MAY fix Core/ decoding (models/clients that drop a field) with unit tests. Commit and push the doc and any Core fixes (Chinese messages with a type prefix). The last line: `STATUS: DONE|PARTIAL - …`. Repo is PUBLIC: no secrets, no IPs, no real data. Never merge.
