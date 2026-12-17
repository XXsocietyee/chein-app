# Roam NRC redesign — report

Branch `proto/roam-nrc`. Spec only for 老城记忆: `handoff/IMPACT-MEMORY-API.md`. No backend repo was touched. Not pushed.

Dark UI, white primary buttons, accent only on data (route, progress, memory dots). Bold italic numerals are the system font. Copy stays Chinese; new English strings were spliced into the one-line `proto/i18n.js` dictionary.

## Addendum

1. Walking isochrone on the roam tab. The big italic number is minutes (default 20, clamp 5–60). Drag the blue dot; the dark map shades the walkable disc (`--r`, 6.2px per minute). On release, 自由漫游 / 官方路线 / 附近 rows with `data-min` above that time hide, and a toast confirms. Help line: “20 分钟后有约？松手只看来得及走到的地方”.
2. Storefront detect. `roam-session` state `at-store` (到店了) shows fixture 河畔咖啡: 通行证 / 商品 / 菜单, 到店自取 / 寄送. The arrive slot hides while that card is up. `at-store` is not in `zz-roam-opt`’s extra state list.
3. Fog toggle. Live walk (`roam-session`) has a 雾 button; class `nrc-fogoff` hides the mist canvas without restarting the walk loop. `#/city-fog` is the embedded mist game (`games/mist.html`), so the one-tap `data-gp="fog-toggle"` sits on that frame and posts `{type:'chein-fog'}` into the game. The rest of City Fog is unchanged. City Monopoly is untouched. No turn-by-turn on the fog walk.
4. Liquid header. History and 老城记忆 use `data-nrc-liquid`: the giant header fades into the nav on scroll and springs back on pull-down (`P.spring`). It is not also translated by `-scrollTop`.
5. Mail tabs on the roam tab (`data-nrc-mail`): only the selected tab shows its name (自由漫游 / 官方路线 / 附近); the others shrink to icons. Tapping the selected tab again shows all three. The minute filter still applies.

Press feedback, 1:1 drag, and release velocity use `P.spring`. Those gesture elements set `transition: none`.

## Pages

Rebuilt in the NRC type scale, adapted to a city walk:

| Page | What you see |
| --- | --- |
| `roam` | Minutes over a faded dark map, white round 开始漫游, side circles, mail tabs |
| `roam-session` | Giant km, 时间 / 配速 / 点亮, pause, City Fog, 雾 |
| `roam-session` recap | Giant km and the stat grid first, then the pace-coloured route |
| `roam-record` | Same summary language for a saved walk |
| `roam-history` | Month groups, map thumbnail, three stats, W / M / Y / 全部 sheet |
| `roam-passport` | Giant km (走过的路 stays 12.6) and the stat row |
| `official-routes`, `official-route` | Route hero, distance / time / stops, white 沿这条线路漫游 |
| `tools-monthly-recap`, `impact-month` | Giant number and stat grid |
| `impact-memory` | Giant find count, confirm / pending / dispute grid, map, your buildings |
| `roam-map`, `roam-nearby`, `roam-start` | Existing flows kept; nearby list rows use the same card language |

Existing state names stay on the page objects (loading, empty, error, signed-out, offline, no-permission, recover, denied, passport-error, partial, in-progress, and the roam-record share states and nearby leader states). Pop-ups and sheets stay; they are restyled, not removed.

## 老城记忆

Option B: a real feature with server data, drawn from fixtures in the prototype. States: `normal`, `empty`, `mine-empty`, `loading`, `error`, `offline`, `signed-out`, `pending-review`, `confirmed`, `disputed`.

`handoff/IMPACT-MEMORY-API.md` specifies list / map / submit / confirm / dispute / withdraw / attribution, the confirm-vs-dispute rule, and error codes. Fixture name for the post office is 邮政大楼.

## Review

Serve `proto/` and open the simulator with a fresh `v` each time. Changing only the hash on the same page id does not reload.

`http://127.0.0.1:8830/index.html?phone&v=1#/<id>`

`http://127.0.0.1:8830/index.html?phone&v=1#/<id>?state=<state>`

`?sheet=<id>` opens a sheet after the page loads.

Simulator used: `2337B386-AC5F-4417-B8B8-012A8DB888BD`.

Screens that were looked at and match this report: roam tab (20 分钟, mail tabs, reach line), live walk HUD, at-store card, walk summary grid, history, period sheet, passport 12.6, official routes, official route 老城慢行, monthly recap, impact-month 23.4 km, nearby map, 老城记忆 normal / empty / pending-review, city-fog with the 雾 button visible beside the letter card.

## Not verified

- Dragging the isochrone, scrolling the liquid header, and tapping the selected mail tab were not driven with a finger.
- `?lang=en` was not screenshotted. The new keys are in `proto/i18n.js`.
- The 雾 control on city-fog was seen; the tap that posts into the game and the live-walk canvas hide were not clicked in the simulator.
- Cold loads of the prototype need several seconds. A shot taken too early is a black frame.

## Open questions

- The isochrone is a minute radius on the prototype map, not a street network.
- The store card is fixture data (河畔咖啡).
- `#/city-fog` is the finished mist game in an iframe. The stand-in `city-fog.js` states are replaced at startup. The visible toggle is the overlay button.
- “漫游记录” and “老城记忆” sit tight under the back button.
- The city-fog 雾 button sits on the lower-right corner of the third riddle. The riddle text stays readable, and 出发 / 图鉴 / 足迹 stay clear.
