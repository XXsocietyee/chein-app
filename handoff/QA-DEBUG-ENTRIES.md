# QA debug entries (R16, QA-290 / QA-270)

Debug builds only. Release compiles none of these (`#if DEBUG`), and none of them grants anything: each one only
opens a native page id in the frame, and every page keeps its own sign-in and data gating.

## Launch arguments

| Argument | What it does |
|---|---|
| `--fixture-world` | Installs `Resources/DebugFixtures/gameplay-fixture-1220.json` as the L19 gameplay data, and puts the fixture's tickets (`k1`–`k3`) into 票夹 (ticket-wallet). Orders, coupons and writes stay live. |
| `--open-page <pageId>[?state=<state>&<key>=<value>…]` | Opens any CheinRoute page id once at launch, after the session restored. `state` is applied as the page state; other keys become page params. |
| `--open-page-delay <seconds>` | Wait before `--open-page` opens (default 0.8). |
| `--debug-open-url <url>` | Existing hook; now also accepts `chein://page/…`. |
| `--look themeN` / `--look fam.pal.font.tN` | Existing: opens a theme in a look. |

Page ids are lower-case kebab (`[a-z0-9-]`, ≤ 64 chars); query keys `[A-Za-z0-9_-]` (≤ 32); a key may appear once.

## Deep links (Debug)

- `chein://page/<pageId>[?state=…&…]` (also `chengyin://page/…`) — same as `--open-page`.
- `chein://ticket/<fixtureId>` (e.g. `chein://ticket/k1`) — with `--fixture-world` only, opens ticket-detail for a
  fixture ticket. Numeric ids (`chein://ticket/42`) keep the real registration link in every build.

## Examples

```sh
xcrun simctl launch booted <bundle-id> --fixture-world --open-page play-hub
xcrun simctl launch booted <bundle-id> --fixture-world --open-page theme-picker
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "play-session?state=intro"
xcrun simctl launch booted <bundle-id> --fixture-world --open-page play-kit
xcrun simctl launch booted <bundle-id> --fixture-world --open-page "ticket-detail?id=k1"
xcrun simctl openurl booted "chein://page/play-hub"
xcrun simctl openurl booted "chein://ticket/k2"
```

## In-app path (approved prototype)

The approved HTML (`origin/proto/integrated-1218`) has no 玩法 → theme-picker entry. Its only tap entry to
`theme-picker` is play-hub › 更多 › 全部主题 (`proto/pages/gameplay/zzzz-r4-1219f.js`), which native already has
(`CheinUI/Sources/L20Play/Hub.swift`). With `--fixture-world`, 票夹 › k1/k2 › 开始游戏 opens play-session on a fixture theme.

Code: `Core/CheinDebugPageLink.swift`, `App/AppSession+DeepLink.swift` (`DebugOpenPageLaunchArgument`, `DebugPageEntry`),
`App/NativeSessionLinkIntake.swift`, `CheinUI/Sources/L01Frame/L01OpenIntake.swift` (state), 
`CheinUI/Sources/L13Orders/L13FixtureTickets.swift`, `App/CheinDataL13OrdersFixture.swift`.
