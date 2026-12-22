# QA debug entries (R16, QA-290 / QA-270)

Debug builds only. Release compiles none of these (`#if DEBUG`), and none of them grants anything on the server: each
one only opens a native page id in the frame. Every page keeps its own sign-in and data gating, except that under
`--fixture-world` the gameplay pages skip their live-app redirects and 票夹 shows the fixture tickets to a guest.

## Launch arguments

| Argument | What it does |
|---|---|
| `--fixture-world` | Installs `Resources/DebugFixtures/gameplay-fixture-1220.json` as the L19 gameplay data, puts the fixture's tickets (`k1`–`k3`) into 票夹 (ticket-wallet, also for a guest), and lets the gameplay pages open natively (see below). Orders, coupons and writes stay live with the real sign-in. |
| `--open-page <pageId>[?state=<state>&<key>=<value>…]` | Opens any CheinRoute page id once at launch, after the session restored. `state` is applied as the page state; other keys become page params. |
| `--open-page-delay <seconds>` | Wait before `--open-page` opens (default 0.8). |
| `--debug-open-url <url>` | Existing hook; now also accepts `chein://page/…`. |
| `--look themeN` / `--look fam.pal.font.tN` | Existing: opens a theme in a look. |

Page ids are lower-case kebab (`[a-z0-9-]`, ≤ 64 chars); query keys `[A-Za-z0-9_-]` (≤ 32); a key may appear once.

## Deep links (Debug)

- `chein://page/<pageId>[?state=…&…]` (also `chengyin://page/…`) — same as `--open-page`.
- `chein://ticket/<fixtureId>` (e.g. `chein://ticket/k1`) — with `--fixture-world` only, opens ticket-detail for a
  fixture ticket. Numeric ids (`chein://ticket/42`) keep the real registration link in every build.

## Gameplay pages under `--fixture-world` (QA-290, R17)

Correction: before R17, `--open-page play-hub` and `--open-page play-kit` did **not** show those pages in the app.
The live frame redirected play-hub to 票夹 (ticket-wallet), showed 暂不可用 (CheinUnavailable) for play-kit,
play-sensor, play-arrive and play-proof, sent play-arrive / play-scan / play-proof / play-merchant to 我的参与,
play-lead to 我的队伍, play-recap to 漫游记录, fe-play / free-explore to 我的订单, and xmas-intro / xmas-hunt to
journey-xmas. The scan and photo kits said 请从正在游玩的站点打开此任务. A guest saw 登录后查看 in 票夹, never k1–k3.

With `--fixture-world` (Debug only) these redirects and gates are skipped, signed in or not, so each id opens its own
native page. The one check is `L19FixtureWorld.opensNative(hosted:)`: true only for a page inside the live app's
frame while the app was launched with `--fixture-world` and the fixture is installed. Without the argument, in
CheinHost (not hosted) and in Release, every page behaves as before.

Prefix each line with `xcrun simctl launch booted <bundle-id> --fixture-world --open-page`.

| Page id | Example | What renders |
|---|---|---|
| `play-hub` | `"play-hub?state=normal"` | The hosted hub: three game cards, 更多 (全部主题 → theme-picker), 我的参与. `signed-out` / `loading` show that state; `active` / `no-active` show the normal hub (the hosted hub has no sample run). |
| `play-kit` | `"play-kit?state=scan"` | The kit gallery on that kit (any of the 25 kit ids), as local practice. Scan and photo kits now run; on a simulator with no camera they use the scripted read / 使用示例照片. |
| `play-sensor` | `"play-sensor?state=compass"` | The sensor task. `done` shows the list until a task is finished (same as the hosted page today). |
| `play-arrive` | `"play-arrive?state=in-range"` | The arrival walkthrough in that state. `f-*` form states open with empty fields (their sample values are previews only). |
| `play-scan` | `"play-scan?state=manual"` | The scanner page. 识别 opens the real scanner (camera fallback on a simulator); sending a code still needs sign-in and a `nodeId`. |
| `play-proof` | `"play-proof?state=capture"` | The photo-proof walkthrough in that state. |
| `play-lead` | `"play-lead?state=leader"` | The leader desk (prototype team). |
| `play-merchant` | `"play-merchant?state=normal"` | The merchant stop (prototype content). |
| `play-recap` | `"play-recap?state=orient"` | The recap in that mode. |
| `fe-play` | `"fe-play?state=dealt"` | Free-explore play in that state. |
| `free-explore` | `"free-explore?state=catalog"` | The free-explore benefit page in that state. |
| `xmas-intro` | `"xmas-intro?state=normal"` | The local Christmas hunt intro (built-in cities). |
| `xmas-hunt` | `"xmas-hunt?state=book"` | The local hunt in that state (book / flip / hunting / xmas-finale no longer go to journey-xmas). |
| `ticket-wallet` | `ticket-wallet` | 票夹 with the fixture tickets k1–k3, also signed out. |
| `ticket-detail` | `"ticket-detail?id=k1"` | That fixture ticket; its entry code is made locally (`FIXTURE-k1`), no request. 开始游戏 → play-session on a fixture theme. |

Already opened before R17 and unchanged: `play-session`, `theme-picker`, `theme-editor`, `orient-world`, `play-nav`,
`playkit-holder`, `station-reveal`, `ar-reveal`. `monopoly`, `city-fog`, `orienteering` are unchanged.

Still not fixture pages (they read live data, as before):

- `play-circle` and `poi-challenge` open natively but read the live server: without `topicId` / `poiId` they show
  missing-param, and poi-challenge shows signed-out for a guest. `"play-circle?topicId=12"` forwards to play-session.
- `roam-history`, `participation-list` and `journey-xmas` are the host's pages and still open there.
- Orders (`order-list`, `order-detail`, `refund`) and coupons (`coupon-wallet`, `coupon-detail`) keep the real
  sign-in: a guest sees their signed-out state and no request is sent. Only 票夹 reads the fixture for a guest.

The L20 pages other than play-kit show the page's built-in prototype content, not records from
`gameplay-fixture-1220.json`; the fixture feeds themes (play-session, theme-picker, ticket 开始游戏) and 票夹.

## Examples

```sh
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "play-hub?state=normal"
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "play-kit?state=photo"
xcrun simctl launch booted <bundle-id> --fixture-world --open-page theme-picker
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "play-session?state=intro"
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "ticket-detail?id=k1"
xcrun simctl openurl booted "chein://page/play-hub"
xcrun simctl openurl booted "chein://ticket/k2"
```

Without `--fixture-world`, `--open-page` still opens the id, but the gameplay pages above redirect as listed in the
correction.

## In-app path (approved prototype)

The approved HTML (`origin/proto/integrated-1218`) has no 玩法 → theme-picker entry. Its only tap entry to
`theme-picker` is play-hub › 更多 › 全部主题 (`proto/pages/gameplay/zzzz-r4-1219f.js`), which native already has
(`CheinUI/Sources/L20Play/Hub.swift`). With `--fixture-world`, 票夹 › k1/k2 › 开始游戏 opens play-session on a fixture theme.

Code: `Core/CheinDebugPageLink.swift`, `App/AppSession+DeepLink.swift` (`DebugOpenPageLaunchArgument`, `DebugPageEntry`),
`App/NativeSessionLinkIntake.swift`, `CheinUI/Sources/L01Frame/L01OpenIntake.swift` (state), 
`CheinUI/Sources/L13Orders/L13FixtureTickets.swift`, `App/CheinDataL13OrdersFixture.swift` (`ticketAccess`),
`CheinUI/Sources/L19Games/L19FixtureWorld.swift` (`opensPages`, `opensNative`), `CheinUI/Sources/L20Play/Catalog.swift`,
`CheinUI/Sources/L19Games/Catalog.swift`.
