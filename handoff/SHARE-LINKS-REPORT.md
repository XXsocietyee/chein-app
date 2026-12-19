# SHARE-LINKS report: short share links, deep-link intake, link cards, QR codes, share funnel

Branch `crit/share-links`, created from `origin/crit/result-share`. This lane adds no new screens. All of the work is
data layer, wiring and infrastructure. Every user-visible change stays off until two things are true:

- the owner fills in a region share host, and
- `POST /api/config/features` turns the flags on.

Today both are empty or off, so the app behaves exactly as it does on `crit/result-share`.

Evidence levels:
- SOURCE_EXISTS: the code is written.
- COMPILED: the app target builds in CI (`cheinui-compile.yml`, iOS Simulator, no signing). That job does not
  build or run the test targets.
- TESTS_WRITTEN: unit tests exist but have not been run. The Core tests run in `ios-ci.yml core-tests`, which uses the
  `xcode-27` runner, and this lane did not dispatch it.
- DEVICE_VERIFIED: nothing in this lane has reached this level.

## What was built

1. **ShareLinkBuilder. Status: COMPILED.** The code is in `CheinUI/Sources/CheinDesign/CheinShareLinkBuilder.swift`.
   - **Targets.** `CheinShareTarget` builds these paths:
     - `/e/{token}`: event invite
     - `/t/{id}`: topic
     - `/r/{id}`: recap
     - `/s/{id}`: stamp
     - `/j/{code}`: team
   - **Hosts.** Each region has one host. `QUESTIFY_SHARE_BASE_URL_CN` and `QUESTIFY_SHARE_BASE_URL_US` go into
     `Config/OwnerValues.xcconfig`, which maps them to the Info.plist keys `QuestifyShareBaseURLCN` and
     `QuestifyShareBaseURLUS`. Both are empty, so no link is built.
   - **Accepted host values.** A host must use https and must have no path, user, query or fragment.
   - **Region.** The app sets the region from `regionalConfiguration.market`: US uses the US host, and everything
     else uses the CN host.
   - **Flags.** Every kind needs the new key `shareLinks`, and some kinds also need the flag for the backend that
     serves their page:

     | Link | Flags |
     |---|---|
     | `/e` | `shareLinks` and `clubRsvp` |
     | `/r` | `shareLinks` and `recapStories` |
     | `/s` | `shareLinks` and `passportSets` |
     | `/t`, `/j` | `shareLinks` only |

   - **No PII.** Links contain only a random token, a public id or a team code, with no query.
   - **Play share sheet.** `L20Share` now uses `/t/{id}` when a short link is available. Otherwise it falls back to
     the old `QUESTIFY_SHARE_BASE_URL` topic page, which is also empty.
2. **Deep-link intake. Status: COMPILED. Device check not done.**
   - **Routing.** `App/NativeSessionLinkIntake.swift` sends `onOpenURL`, `onContinueUserActivity` and the debug
     launch argument to `ShareLinkRuntime` first (`App/ShareLinkRuntime.swift`), and only for links on a configured
     share host. The runtime resolves each link as follows:

     | Link | What happens |
     |---|---|
     | `/t/{id}` | Opens `topic-detail` through a `CheinOpenRequest` |
     | `/e/{token}` | Calls `GET /api/club/event/invite/{token}` (`Core/ClubEventInviteResolver.swift`, from be-clubs [#418](https://github.com/XXsocietyee/chengyin/pull/418) `docs/api/club-loop-rsvp.md` §5), then opens `activity-detail`. An unknown or rotated token lands on home. |
     | `/j/{code}` | Uses the existing `TeamInvitationRoute` landing, which keeps its own sign-in gating |
     | `/r/{id}`, `/s/{id}` | Lands on home. No native page shows another player's recap or stamp yet, because that page is waiting for HTML review. |

   - **Flags off.** When the flags are off, the link falls through to the existing intake unchanged.
   - **Cold launch.** A link that arrives on a cold launch waits for the first flag read before it is routed.
   - **Production guard.** The event lookup and the flag read run only when the host is not China production, or
     when the production route is admitted. The lookup is not on the production allowlist, so in practice it runs on
     TEST only.
   - **Docs.** `docs/release/AASA.md` has a new section with the path list, parser rules, the share-host AASA JSON
     (`docs/release/aasa-share.json`), the web page meta requirements and the entitlement step.
3. **LPLinkMetadata. Status: COMPILED.**
   - `CheinShareLinkItem` (`CheinDesign/CheinShareItem.swift`) is a `UIActivityItemSource` that returns
     `LPLinkMetadata` with the title, the card image, the icon and the URL.
   - `CheinShareSheet` presents it with the exported image.
   - The play share button uses this sheet only when a short link exists. Otherwise it keeps the SwiftUI `ShareLink`
     it has today.
4. **QR code on the exported card. Status: COMPILED.**
   - `CheinShareQR` draws the QR with `CIQRCodeGenerator` at correction level M, without interpolation.
   - `L20ShareCard` shows it in the footer only when a link exists. With no link, the 3:4 and 9:16 exports are
     unchanged.
5. **Share funnel analytics. Status: COMPILED, TESTS_WRITTEN.**
   - **Events.** The four events are added to the Core `AnalyticsEventClient`. The payloads are built by
     `Core/ShareFunnelAnalytics.swift`.

     | Event | When it fires |
     |---|---|
     | `share_created` | The share sheet completes, or the user taps copy link. It carries the activity type as the channel. |
     | `link_opened` | A share link is opened |
     | `detail_visible` | The frame opens a page whose `CheinOpenRequest` came from a share link |
     | `run_started` | `L19Model.loadLivePlay` reaches an active play |

   - **Properties.** Only `link_type`, `channel`, `open_source`, `page` and `entry_channel`, plus a public `bizId`.
     No token, team code, member id or name is sent. Every payload passes the existing sanitizer.
   - **`run_started`.** Its `entry_channel` is `share_link` when the same topic or activity was opened from a link
     within the last 24 hours (`ShareFunnelAttribution`), and `in_app` otherwise. It is sent once per scope per launch.
   - **Event-level `entryChannel`.** `AnalyticsQueuedEvent.entryChannel` is sent only while `platformMetrics` is on, as
     B06 [#416](https://github.com/XXsocietyee/chengyin/pull/416) requires.
   - **Gating.** All four events are tracked only while `shareLinks` is on.
6. **WeChat mini-program card. Status: NOT BUILT, because the SDK is not linked.**
   - `Vendor/WechatOpenSDK/` does not exist, so `QF_HAS_WECHAT_SDK` compiles to 0.
   - No dependency was added. The steps are below.
7. **Unit tests. Status: TESTS_WRITTEN.**
   - `CheinUI/Tests/CheinAppTests/ShareLinkBuilderTests.swift` covers the builder, the hosts, flag gating, no
     query or PII, the parser round trip, 18 rejected shapes, and QR rendering.
   - `Tests/CoreTests/ShareFunnelAnalyticsTests.swift` covers:
     - every funnel payload and the sanitizer
     - the B06 channel-code rule
     - attribution
     - `entryChannel` on the wire, in Codable and in `track`
     - the invite resolver's request and decode
     - the new flag keys

## What is needed before it turns on

- **Backend, blocking:**
  - Add `share_created`, `link_opened`, `detail_visible` and `run_started` to `ApiAnalyticsController.ALLOWED_EVENTS`.
    Today an unknown name rejects the whole batch, which is why the client sends these events only while
    `shareLinks` is on.
  - Add a `shareLinks` key, default false, to `/api/config/features`.
- **Backend web pages:**
  - Pages for `/e` already exist in [#418](https://github.com/XXsocietyee/chengyin/pull/418) (the API; the HTML
    page is still to be built).
  - `/t`, `/r`, `/s` and `/j` have no web page yet, and `/r` and `/s` have no public read endpoint yet.
- **Owner:**
  - Choose the two share hosts and set `QUESTIFY_SHARE_BASE_URL_CN` / `_US`.
  - Host `aasa-share.json` on each host.
  - Add `applinks:<host>` to `Config/QuestifyAssociatedDomains.entitlements`.
  - Set `QUESTIFY_ASSOCIATED_DOMAINS = YES` (see `docs/release/AASA.md`).
- **HTML review:** a native page for opening someone else's recap or stamp from a link. Until then, `/r` and `/s` land
  on home.

## WeChat mini-program card: exact steps (the SDK is not linked)

1. **Owner, Open Platform.**
   - Bind the mini-program to the app's 开放平台 account. Both must belong to the same legal entity.
   - Note the mini-program's original id (`gh_…`) and a page that accepts `?t=<token>` and `?id=<id>`, for example
     `pages/event/detail`.
2. **Owner, SDK.** Put the official `WechatOpenSDK.xcframework` in `Vendor/WechatOpenSDK/`.
   `tools/generate_project.py` already links it when that folder exists, and adds `-ObjC -lc++ -lz -lsqlite3` and the
   WebKit, Security and CoreGraphics frameworks.
3. **Config.**
   - Add `QUESTIFY_WECHAT_MINIPROGRAM_USERNAME` (`gh_…`) and `QUESTIFY_WECHAT_MINIPROGRAM_PATH` to
     `Config/OwnerValues.xcconfig`, both empty by default.
   - Map them to Info.plist keys `QuestifyWeChatMiniProgramUserName` / `…Path`.
   - Set `QUESTIFY_WECHAT_SDK_APPROVED = 1`, which is the existing bridge gate.
4. **Bridge.** Add `- (void)shareMiniProgram:(NSString *)userName path:(NSString *)path webpageURL:(NSString *)url
   title:(NSString *)title description:(NSString *)desc hdImage:(NSData *)image completion:(void (^)(BOOL))done`
   to `App/QFWeChatSDKBridge.h/.m`, inside `#if QF_HAS_WECHAT_SDK`. It should:
   - Build `WXMiniProgramObject` with `userName`, `path`, `webpageUrl` (the CN share link, used as the fallback for
     WeChat older than 6.5.6 and for iPad) and `hdImageData`.
   - Set `miniProgramType = WXMiniProgramTypeRelease`.
   - Wrap the object in `WXMediaMessage` (title, description, thumbnail) and `SendMessageToWXReq`, with
     `scene = WXSceneSession`. Cards can only go to chats; Moments opens a single page instead.
   - Call `[WXApi sendReq:completion:]`.
   - Return NO when the SDK is not linked.
5. **Image.** Re-encode the 5:4 card as JPEG, lowering the quality until it is at most 128 KB, and send that as
   `hdImageData`.
6. **App wiring.**
   - Show a "微信好友 / WeChat" choice only when all of these hold: `sdkLinked`, `installedAndSupported`, both config
     values are non-empty, and the link's flags are on.
   - The mini-program path is `path + "?t=" + token` for events and `path + "?id=" + id` for topics. Never put a
     member id or name in it.
   - Report `share_created` with channel `wechat_miniprogram`.
7. **Verify** on a device with WeChat installed (TEST backend). This choice is a new share option, so it needs the
   owner's HTML review first.

## Files in other lanes (minimal edits, named in the commit messages)

- crit-play:
  - `L20Play/L20Share.swift`: short link, QR, and the metadata share sheet.
  - `L19Games/L19Model.swift`: one `run_started` report on an active play.
- L01: `L01Frame/L01OpenIntake.swift` gains one `detail_visible` report.
- CheinRoute: `CheinOpenRequest` gains an optional `entryChannel`, which defaults to nil.
- Core shared files:
  - `AnalyticsEventClient.swift`: 4 allow-listed names, plus an optional `entryChannel`.
  - `LaunchFeatureFlags.swift`: 5 known keys.

## Checks

- **Contract checks.** pytest isn't installed on this Mac, so I ran the 14 `Tests/ContractChecks` files that mention
  the touched files with a small direct runner, on this branch and on the base. The results are identical (12
  files pass, and the same 2 fail on both), so this branch adds no new failures.
- **No local tools.** No xcodebuild, simulator or local Swift build was used.
- **CI.** `cheinui-compile.yml` run on the last code commit: see the CI line below.
