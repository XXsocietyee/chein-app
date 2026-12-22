You are one cloud agent in the repo XXsocietyee/chein-app (public). Task: the native groups of City Orienteering on the channel page. The owner approved the channel page of the app as it is and wants the game to be part of it: no separate in-game messages page, no swipe screens. The page itself belongs to lane ui-3; you build the game's part.

## Read first
- `channel-lobby/city-lobby.js` on `origin/design/ui1-1222`: the HTML of the game's part. It hangs its groups into the approved page. The groups, rows, sheets, words and order in it are the specification.
- The approved page: `proto/pages/channel/discord.js`, `discord2.js`, `_shared.js` on `origin/proto/studio-1221` (styles `.dc-cat`, `.dc-cath`, `.dc-ch`, `.dc-vu`, `.dcx-inv`, `.dcx-sh`, `.dcx-q`, `.dcx-list`). Its native form is `CheinUI/Sources/L01Frame/L01Channel.swift` (category header, voice row, 72 pt rail, banner 128 pt, sheets). Take the same measures, fonts and colours; you cannot import L01Frame.
- `CheinUI/Sources/CheinRoute/CheinChannelGuest.swift` on `origin/ui/channel-guest-1222`: how the game hands its part to the page. `CheinCityShell.swift` on `origin/ui/games-shell-1222`: the page opens as a full page over the paused game; `visit.close()` and `visit.signIn()`.
- `handoff/NATIVE-RULES.md`. `L19CityPlay.swift`, `L19CityPlayData.swift`, `L19CityChannel.swift`, `L19CityChannelCopy.swift` in `CheinUI/Sources/L19Games`: the data, the rules and the first design, which this replaces.

## Branch
`ui/city-lobby-1222` from `origin/ui/games-shell-1222`, then merge `origin/ui/channel-guest-1222`. One DRAFT PR into `ui/preview-1220`, title `[WIP] City Orienteering on the channel page`, first line "Merge after #723 and #806". You may push to this branch at any time, also when you are woken by a comment. Do not push to any other branch.

## Build
New files in `CheinUI/Sources/L19Games`: `L19CityLobby.swift` (the groups), `L19CityLobbySheets.swift`, `L19CityLobbyModel.swift` (which sheet is open; pure rules), `L19CityLobbyCopy.swift`. Keep each file under 400 lines.

1. **Guest.** `L19CityPlay` sets `CheinChannelGuests.shared` with id `city-game`, name 城市定向 / City Orienteering, a subtitle with the number only (`23 在玩` / `23 playing`; no city, the app sends none), menu 邀请好友, 隐身 or 公开显示, info = the game's sheet, invite = the invite sheet. Set it in `gameOpened` once `available` is true, or when `available` turns true while the game is open; set it again when the number or the visibility changes; remove it in `gameClosed`, on sign-out and when the switch goes off. Never set it while the game is closed.
   Icon and banner are paths in CheinAssets: use the two pictures of the HTML if the package has them, else ones that it has; do not add pictures.
2. **Groups**, in this order, each with the page's group header that folds:
   - the arriving invite as the pill of the approved page (`.dcx-inv`), closed by default, with 拒绝 and 接受 when open;
   - 组队: my team as a channel row with n/4 and the members under it (tap: team sheet); without a team one row 创建队伍; the plus of the header offers 创建队伍 and 输入队伍码;
   - 在玩 · N: at most five people, friends first, relation 好友 / 同俱乐部 as the second line, one button 邀请 / 已邀请 (tap on 已邀请: 撤回邀请); 接受 when this person invited the player (`InviteButton.accept`); 全部 opens the full list; tap on a person: 邀请, 举报, 拉黑 as a system menu or confirmation dialog.
   - nobody else here: 暂无其他玩家 with the action 邀请好友.
3. **Sheets**, system sheets with detents:
   - team: four seats, time left, the four phrases, 邀请, 队伍频道, 分享, the code with 复制, 离开队伍. **Only the leader gets a code from the server**: the code row and 分享 show for the leader only. The question before leaving says 队伍将解散 only to the leader.
   - invite: the people who can be invited now, and 分享 for the leader; without a team 分享 creates one first.
   - enter a code: ten characters, big field, 加入. Wrong code: one short line under the field.
   - the game's sheet: picture, name, number, 公开显示 switch.
4. **Phrases.** Take `CheinCityMessagesPhrases.swift` and its tests from `origin/ui/city-messages-1222` (that PR will not ship). The four phrases are READY 准备好了, WAIT 等我一下, ARRIVED 我到了, HELP 需要帮忙. Sending one disables that button shortly and gives a light tap. `PHRASE_TOO_FAST` is not a failure: say 请稍后再发 / Try again shortly. A 404 `CREW_OFF` hides the row. The phrases belong to the team chat; no other data from that branch.
5. **First visit.** While `needsAsk` is true the page asks once with a system alert: 允许其他玩家看到你？ / 仅显示头像和昵称, 允许, 不允许. Both answers are sent. Never mention place, distance or progress, and never show them.
6. **The switch is read once.** `connect()` reads `playTogether` once after sign-in; when that read fails there is no channel until the next launch. Let the read tell "off" from "could not read" and read again when the game opens and once more 30 s later while it is open. A real "off" is not asked again in the same visit. The live client of this is in `App/`.
7. **States** come from `L19CityPlay.phase`: loading (quiet rows, no spinner page), signed out (登录 calls `visit.signIn`: put it into the guest's view through the model; the page may be open when the session ends), offline and failed: one short title and 重试. The rest of the channel page stays usable.
8. **Not in the app yet, because the server cannot do it:** other people's open teams, 公开队伍, 动态, the game's own text channels. Do not build them, do not show placeholders, do not mention them in the interface. Leave no dead code for them.
9. `L19CityChannel` stays as the fallback until the page is connected. Do not change the button, the invite pill over the game (`L19CityInviteNotice`) or `L19GameShell`.

## Texts
Owner's rule: professional product terms, no colloquialisms, no developer words, no sentences that explain a control, labels of one noun or verb, errors one short line. Use the words of the HTML. Rewrite the lines of `L19CityChannelCopy` that break the rule and that these views use, for example 没成功，再试一次 → 操作失败，请重试 / Couldn't complete. Try again; 没改成，开关已经回到原来的样子 → 设置未更改 / Setting not changed; 还不确定成没成功，点重试会再发同一个请求 → 网络超时，请重试 / Timed out. Try again; 没发出去，再试一次 → 发送失败，请重试 / Couldn't send. Try again; 没读出来，稍后再试 → 加载失败 / Couldn't load. Chinese and English always together. What blocking does stays said before the player confirms it.

## Rules
- System controls, Dynamic Type up to the accessibility sizes, VoiceOver labels and values (a row says name, relation and state; the seat of an unknown mate says 队友), 44 pt targets, Reduce Motion, Reduce Transparency. Haptics through the counters of `L19CityPlay`, no sounds. Black, white and grey; the green dot of the approved page for presence; red only for leaving and blocking.
- Nothing about teams, people or codes is stored on the phone or written to a log. `privacySensitive()` on the code.
- Tests in `CheinUI/Tests/L19GamesTests` for the pure rules: order of the rows, seats, who sees the code, button per person, when the guest is set and removed, the retry of the switch, the phrase answers.
- Run the checks that work on Linux: `Tests/ContractChecks/check_english_copy.py`, `check_native_rules.py --baseline`, `check_default_styling.py --baseline`. Do not loosen a baseline.
- No build, no macOS workflow, no label `ci-mac`, no `project.pbxproj`. EVERY commit subject ends with `[skip ci]`; trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit in small steps, push early.
- PR body: what was built, what was not compiled or run, how each part of the HTML maps to a view, open questions; then `## Shared entries` with one fenced json block for files that need an entry in shared lists (`{}` if none); end with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- No personal data, secrets or private addresses in the repo or the PR. Do not write "owner review" for anything.
- When finished, stop. Answer comments on your PR on the same branch.
