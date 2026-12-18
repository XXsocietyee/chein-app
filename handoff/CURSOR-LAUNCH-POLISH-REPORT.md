# Cursor lane: launch polish — report, 2026-12-18

Branch `cursor/launch-polish` (from `origin/native/launch-1217` at `9283ba2fe`). Every commit is pushed. No local
xcodebuild, no simulator, no `/Volumes/iOS_Dev_Drive`, no production data, no keys.

## Commits

| commit | what |
|---|---|
| `d6ba1c733` | onb-stamp: the Photos purpose string names the first-stamp photo, and the passport shows the photo |
| `0444dded9` | settings: ICP filing row on About, read from `QUESTIFY_ICP_FILING` (empty, so the row is hidden) |
| `e322fe937` | share: copy-link URLs built from `QUESTIFY_SHARE_BASE_URL`, and hidden while it is empty (follow-up, see section 5) |

## 1. onb-stamp

- `NSPhotoLibraryAddUsageDescription` now reads:
  - en: "Save your first stamp photo, a walk card, a medal card, a city stamp slip, or a club game code to Photos when you choose to save it to Photos."
  - zh-Hans: "仅在你选择存到相册时，将第一枚印章照片、足迹卡、勋章卡、城市签小票或俱乐部游戏码添加到相册。"
  - Changed in the same way in `Config/Info.plist`, `Resources/InfoPlist.xcstrings` and the Photos primer body
    (`App/DesignSystem/CYPermissionPrimer.swift`, which shows the same purpose text).
  - The wording changed from "when you choose Save to Photos" to "when you choose to save it to Photos" because
    onb-stamp uses a switch (同时存到系统相册), not a "Save to Photos" button.
- Contract check: `tools/archive_unsigned.py` `check_usage_strings` already required the Info.plist English to match
  the catalog. It now also fails if the English string lacks "first stamp photo" or the zh-Hans string lacks
  "第一枚印章照片". No other check pins the exact wording. `python3 tools/archive_unsigned.py` passes
  (`preflight: ok`).
- Passport: `OnbStampPage` (`CheinUI/Sources/L01Frame/Onboarding.swift`) loads `OnbStampStore.standard.load()` when
  the `stamp-done` state appears. `L01OnbPassport` then shows that photo in the first slot, cropped to the ink-stamp
  shape with a 3 pt seal-ink border, using the same landing animation. This only happens in the live app
  (`cheinLoginHost == .host`), and not after the player chose "先不拍，直接盖印" in the same session. Previews, the
  review host and the reference snapshots keep the red ink glyph. No new UI, no new copy. The roam passport only
  shows counts, so it was not changed.

## 2. ICP 备案号

- `Config/OwnerValues.xcconfig`: `QUESTIFY_ICP_FILING =` (empty). No number was made up.
- `Config/Info.plist`: `QuestifyICPFiling = $(QUESTIFY_ICP_FILING)`.
- `Core/SettingsAboutContracts.swift`: `SettingsAppInformation.icpFiling` uses the existing cleaning rule: blank or
  an unexpanded `$(` value becomes nil.
- The live About page is CheinUI `AboutScreen` (`CheinAppRoot` is always mounted, so `CheinNativeUI.enabled` has no
  caller). It gets `L15SettingsAbout.icpFiling` from `App/CheinDataL15SettingsLive.swift` and shows an
  "ICP 备案号 / ICP filing" row, with no chevron, at the end of the menu group. Tapping the row copies the number.
- `App/SettingsAboutView.swift`, the older page that can still be reached from `SettingsView` and
  `MPReviewedPageScreen`, shows the same row in its app-facts list next to the market row.
- With the empty default, both rows are hidden. To ship the row, set `QUESTIFY_ICP_FILING` to the real filing number.
  `docs/release/support-playbook.md` and `docs/release/community-guidelines.md` still contain
  `[ICP_FILING_PLACEHOLDER]`. Those docs are not bundled, and I left them unchanged.

## 3. Release entitlements

Already done by the launch lane in `9283ba2fe` ("launch: prepare build 24 without Apple Pay"), which this branch
starts from. Neither `Config/Questify.entitlements` nor `Config/QuestifyAssociatedDomains.entitlements` has
`com.apple.developer.in-app-payments`. Both still carry `aps-environment`, `com.apple.developer.applesignin` and
`group.com.chengyinhub.chengyinApp`. `git fetch` found nothing newer on `origin/native/launch-1217`, so I made no
change.

## 4. Release readiness grep (report only)

Scope: `App`, `Core`, `CheinUI/Sources`, `LiveActivityWidget`, `Resources`, `Config`. Excluded: `#if DEBUG` blocks,
`App/DesignFixtures/**`, `*Fixture*` and `*Synthetic*` files, and `#Preview` blocks. Detector strings inside the
audit contracts (for example `Core/AppStoreSubmissionReadinessAudit.swift:44-45`) are not listed.

### Placeholder strings
- `PLACEHOLDER`, `lorem`: none in shipping code or bundled strings. The only `lorem` hits are substrings of
  "explore".
- `TODO`: `App/MPGap/PlayRoam/PlayRoamRound4Views.swift:181` is a code comment (`// TODO: MPAsset.FeatureIcon.all`),
  so players never see it.
- `invalid.example`:
  - `Config/Base.xcconfig:2` `PRODUCT_BUNDLE_IDENTIFIER = invalid.example.questify.ios`. `Config/Release.xcconfig:6`
    overrides it with `com.chengyinhub.chengyinApp`, and `tools/check_release_preflight.py` passes.
  - `Config/QuestifyWorkshopSandbox.storekit:23` is a sandbox StoreKit file, not shipped.
  - `App/ReleaseArchiveChecklistSectionView.swift:66,111` is a default argument and copy inside a view that nothing
    in the app uses (dead code).
- `测试`:
  - `App/ExternalGameReviewScreens.swift:164-165, 172, 434, 438, 460, 467` contain "测试价 / 付费（测试）/ 现金激励（测试）".
    Line 165 shows even with money off. Today the only non-fixture entry point is `ExternalGameImportView`, and
    nothing outside `App/DesignFixtures` creates that view, so it can't be reached in Release. Clean these up before
    that screen gets a live entry.
  - `Resources/Localizable.xcstrings` key `homeFeed.beta` = "测试版". No code reads this key (dead).
  - `App/FinalReleaseSignoffAndZeroGapCertificateView.swift:62,69,196` and
    `App/ZeroRegressionLegacyServerIsolationSectionView.swift` are internal sign-off views that nothing uses (dead
    code).
  - The other 28 `测试` values in `Localizable.xcstrings` are `*.fixture*` / `*.synthetic*` / `templateMedia.test*`
    keys. They are only used by fixture-support files that sit inside `#if DEBUG`.

### Debug menus reachable in Release
No debug menu, developer panel or secret gesture was found. The About logo's 5-tap
(`CheinUI/Sources/L15Account/AboutScreen.swift:210`) only shows the company name in a toast. Some switches outside
`#if DEBUG` can only be turned on by a launch argument, an environment variable or a defaults key, none of which a
player can set in an App Store build:
- `App/ReviewedAreaSwitch.swift:148`: `QUESTIFY_TEST_AREA_SWITCHES=1`. Non-production hosts only; production stays
  closed.
- `App/CityKit/CityLiveOnMap.swift:22`: `--city-live-on-map` or the defaults key `cityLiveOnMapV1`. A feature that
  is off by default.
- `App/ClubPlayerWizards.swift:7`: `--uitesting-club-operations` switches to the flat club-create form.
- `App/DesignSystem/CYDS.swift:260`: `--appearance light|dark`.
- `Core/CB51LocalDiagnostics.swift:37`: env `QUESTIFY_CB51_DIAGNOSTICS`, which turns on local signposts only.
- `App/QuestifyApp.swift:668-670`: `CheinNativeUI.enabled` (`--chein-ui` or the `chein.nativeUI` default) has no
  callers. Its doc comment ("Off by default until the owner signs off") is stale, because `CheinAppRoot` is always
  used.

### Production URLs other than `https://www.chengyinhub.com/prod-api/`
The API base is only that value: `Config/Release.xcconfig:8`, `Config/China.Production.xcconfig:9` and
`Config/UnitedStates.Production.xcconfig:11`. Development configs use `http://127.0.0.1:8099` (not Release).
Other hard-coded production hosts:
- `App/MPGap/XmasHunt/XmasHuntModels.swift:48`: `https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/xmas/catalog.json`
  (fetched directly from OSS, not through the API).
- `App/NativeR2/Games/PlayXferParityKit.swift:137`: `https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/`
  (asset base).
- Image-host allow lists: `Core/PlayStationImage.swift:90`, and
  `App/NativeR2/FreeExplore/NativeStampAlbumView.swift:391-392`, which also allows
  `xianghuioss.oss-cn-shanghai.aliyuncs.com`. That is a second bucket; confirm it is ours. The full bucket list is
  in "Hard-coded OSS buckets" below.

### Hard-coded OSS buckets

Two buckets, both Aliyun OSS `oss-cn-shanghai`, hard-coded in shipping code and resources. There are 18 hits in
`App`, `Core`, `CheinUI`, `LiveActivityWidget`, `Config` and `Resources`. I also searched for other storage or CDN
hosts (`myqcloud`, `qiniu`, `clouddn`, `cdn.`) and found only the test host `cdn.example.invalid` in
`App/DesignSystem/CYCachedAsyncImage.swift:344`.

**`chengyin-oss.oss-cn-shanghai.aliyuncs.com`** (17 hits):

| file:line | what it does |
|---|---|
| `App/MPGap/XmasHunt/XmasHuntModels.swift:48` | `remoteURL` = `…/upload/xfer-20261207/xmas/catalog.json`. The Christmas hunt catalog is fetched straight from OSS, not through the API. |
| `Resources/XmasHuntCatalog.json:1` (12 URLs) | Bundled fallback catalog. City backgrounds `…/upload/xfer-20261207/xmas/img/{bj,cd,gz,hk,hrb,mo,qd,sh,sz,tj,xa}-bg-1.jpg` and `…/xmas/img/rk-107.jpg`. |
| `App/NativeR2/Games/PlayXferParityKit.swift:137` | `base` = `…/upload/xfer-20261207/`, the asset base for the ported mini-program games. |
| `App/NativeR2/FreeExplore/NativeStampAlbumView.swift:391` | `StampAlbumPicURL.trustedHosts`, the hosts the stamp album trusts for `picUrl`. |
| `Core/PlayStationImage.swift:90` | `secured(_:)` upgrades `http://` to `https://` for this host and `www.chengyinhub.com` only. |
| `App/DesignFixtures/XmasHuntFixtures.swift:9` | `imageBase` `…/xmas/placeholder/`. Fixture only, not reachable in Release. |

**`xianghuioss.oss-cn-shanghai.aliyuncs.com`** (1 hit):

| file:line | what it does |
|---|---|
| `App/NativeR2/FreeExplore/NativeStampAlbumView.swift:392` | `StampAlbumPicURL.trustedHosts`. This is the only place the bucket appears. Confirm it belongs to us; if it doesn't, remove it. |

Not a fixed host but related: `Core/ClubProfileMediaUpload.swift:255` and `Core/PlayCreatorTailRoutes.swift:220` rewrite
any `http://<bucket>.oss-<region>.aliyuncs.com/` upload URL to `https`. That is a pattern, so any bucket matches.
- `https://chein.app` share links. That is not our domain (Universal Links use `www.chengyinhub.com`):
  - `CheinUI/Sources/L06Messages/Session.swift:236` "复制链接" copies `https://chein.app/share`.
  - `CheinUI/Sources/L12Passes/Model.swift:90` `shareURL = "https://chein.app"`, copied by
    `CheinUI/Sources/L12Passes/Session.swift:57`.
  - `CheinUI/Sources/L19Games/L19Model.swift:656` `copyShareLink()` copies `https://chein.app/share`.
  - `CheinUI/Sources/L02Discover/Scan.swift:371` uses `chein.app/t/CY-7Q2K` as sample text in the link sheet.

  This was prototype copy, and players would have copied a link to a domain we don't serve. Fixed in the follow-up;
  see section 5.
- Expected, and not a problem: `www.chengyinhub.com` Universal Link and share pages
  (`Core/InboundLinkCatalog*.swift`, `Core/AppUniversalLinkRouter.swift`, `App/RoamHistoryViews.swift:647`,
  `App/SocialInviteHistoryView.swift:30`), WeChat UL `https://www.chengyinhub.com/app/`, map and POI source links
  (amap, Apple Maps, government and venue sites), and attribution links (game-icons.net, ansimuz.itch.io).

## 5. Follow-up: share links (`e322fe937`)

- `Config/OwnerValues.xcconfig`: `QUESTIFY_SHARE_BASE_URL =` (empty), next to the ICP key. Write it as
  `https:/$()/host/path`. `Config/Info.plist` carries it as `QuestifyShareBaseURL`.
- `CheinUI/Sources/CheinDesign/CheinShareLink.swift`: `CheinShareLink.base` is nil when the value is blank,
  unexpanded (`$(`), not https, has no host, or has user info, a query or a fragment. `link(_ path:)` joins the base
  and a path with exactly one `/`.
- **When it is empty (the default),** the three copy-link actions that used to copy `https://chein.app…` are hidden.
  The functions also return early, so nothing is copied and no "已复制链接" toast shows:
  - Messages (`L06Messages`): `L06Session.copyLink()` and a new `copyLinkItem`. The action is left out of the post
    long-press menu, the post nav "more" menu and the other-user post "more" menu (`PostViews.swift`), the card
    context menu (`PeopleViews.swift`), and the share sheet target list (`ChannelViews.swift`).
  - Passes (`L12Passes`): `L12Data.shareActions` leaves out the `copiesLink` action, and `L12Data.shareURL` is now
    optional (`Model.swift`, `Session.swift`).
  - Games (`L19Games`): the 复制链接 target in `L19ShareBoard` is hidden, and `copyShareLink()` returns early.
  - Scan link sheet (`L02Discover/Scan.swift`): the sample line reads "邀请链接 · 来自 阿柚 的邀请" /
    "Invite link · Invite from A-You".
- **When it is set,** the links keep their old paths on the new base: messages and games copy `<base>/share`, passes
  copy `<base>`. The scan sample shows `<host>/t/CY-7Q2K · …`. No new UI or copy beyond the neutral scan line.
- Not changed: many other CheinUI pages have a "复制链接" action that only shows a "Link copied" toast and copies
  nothing. Examples: `L01Frame/Session.swift:675`, `L08Clubs/ClubDetail.swift:2364`, `L17Topics/Topics.swift:390`,
  `L02Discover/Chrome.swift:402`. They copy no wrong domain, but the toast claims a copy that didn't happen. That is a
  separate cleanup. (The teams invite sheet, `L10Teams/Support.swift:1284`, copies the team code. That is fine.)
- No unit test was added. The CI compile check builds the app, not the CheinUI test targets, so a new test could not
  be checked from here.

## Checks run here

- `python3 tools/archive_unsigned.py`: `preflight: ok`.
- `python3 tools/check_release_preflight.py`: PASS. `python3 tools/check_l2_environment_configs.py`: OK.
- Contract tests that read the touched files (`test_settings_native`, `test_pages_shezhi_shezhi`,
  `test_roam_share_photo_save`, `test_entitlements_contract`, `test_release_prep`, `test_wechat_sdk_adapter`, and
  others) give the same result before and after these commits. The failures they report were already on the base
  commit: `test_roam_share_photo_save.test_source_rechecks_exact_owner_and_complete_record`,
  `test_release_prep.test_release_preflight_passes_on_repo_and_detects_open_switch`, and some in
  `test_g2_pages_player`, `test_accessibility_hardening_wave` and `test_pkg19_login_deletion_chain`.

## Compile

**Green.** `CheinUI compile check` run [50305339204](https://github.com/XXsocietyee/chein-app/actions/runs/50305339204)
on `0444dded9` (both code commits): `** BUILD SUCCEEDED **` (iOS Simulator, no signing), no `error:` lines. An
earlier run (50304635841, on `d6ba1c733` only) was cancelled by the workflow's concurrency group when the second run
started. This report commit changes only Markdown.

Follow-up: run [50336160801](https://github.com/XXsocietyee/chein-app/actions/runs/50336160801) on `e322fe937`
(share links) is also green: `** BUILD SUCCEEDED **`, no `error:` lines. For this commit,
`tools/archive_unsigned.py`, `tools/check_release_preflight.py` and `tools/check_l2_environment_configs.py` still
pass. The three failures in `tools/tests/test_swift_source_basenames.py` were already on the base commit.

## Not checked

No simulator or device run. The passport photo slot and the ICP row have not been seen on screen.
