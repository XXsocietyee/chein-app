You are one cloud agent in the repo XXsocietyee/chein-app (public). Task: add one page to the web prototype and take pictures of it. You do not design: the page is written.

## 1. The page
- Branch `proto/ui1-channel-lobby-1222` from `origin/proto/studio-1221`.
- Take `channel-lobby/city-lobby.js` from `origin/design/ui1-1222` and add it as `proto/pages/channel/zz-city-lobby.js`, registered the way the other pages of that folder are (find out how; do not commit `proto/dist`). It must load after every other file of `proto/pages/channel`. It adds the page `game-channel` (states normal, invited, team, quiet, ask), the page `lb-game` and the sheets `lb-*`. No existing file of `proto/pages` or `proto/proto.js` changes: these pages are approved and final. If the page needs a change in one of them, stop and say so in the PR.
- The normal channel tab must look the same as before for the servers that were there. If the new server `city` shows up in it, that is expected only as one more icon in the left rail.

## 2. The pictures
Use a headless Chromium (Playwright or puppeteer; install it if it is missing). Viewport 390 x 844, device scale factor 2, JPEG quality 85, animations finished, fonts loaded. Open the prototype in its phone-only form (`?phone`, English with `&lang=en`; the page is chosen with the hash, for example `#/game-channel?state=team`; `Proto.openSheet('lb-team')` opens a sheet).
Chinese: 01 normal, 02 normal scrolled to the end of the groups, 03 invited, 04 team, 05 team + sheet `lb-team`, 06 sheet `lb-invite`, 07 quiet, 08 ask, 09 sheet `lb-server`, 10 a tap on a player row, 11 sheet `lb-code`, 12 sheet `lb-here`, 13 `lb-game`, 14 the approved page `channel` for comparison.
English: 01, 03, 04, 05, 08.
Commit them to the separate branch `shots/ui1-channel-lobby-1222` (one commit on top of `origin/proto/studio-1221`, folder `shots/ui1-channel-lobby/`, names `01-normal-zh.jpg` …). That branch is never merged; no PR for it.

## 3. Look at every picture
Open each picture and compare it with 14, the approved page. Repair in `zz-city-lobby.js` only what is plainly broken: text that is cut off or overlaps, a row that does not line up with the approved rows, an English text that stayed Chinese (names of people may stay), a missing picture, a control under the home indicator. Same type sizes, same row heights, same colours as the approved rows. Do not add texts, colours or parts. Take the pictures again after a repair. Write everything else you notice into the PR as a list.

## Rules
- You may push to the two branches named above at any time, also when a comment wakes you; to no other branch. Every commit subject ends with `[skip ci]`; trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Push early.
- One DRAFT PR from `proto/ui1-channel-lobby-1222` into `proto/studio-1221`, title `[WIP] proto: City Orienteering on the channel page`. Body: what was added, how it was checked, the list from step 3, the name of the picture branch. End with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- No personal data, no private addresses, no pictures of other apps. Do not write "owner review" for anything.
- When finished, stop.
