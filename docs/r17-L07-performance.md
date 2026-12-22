# r17-L07 · Performance P0 (roadmap #7): app parity review

Date: 2026-12-22. Mini program counterpart: `XXsocietyee/chengyin` branch `feat/r17-L07`, `docs/delivery/r17/L07.md`.

Roadmap #7 is a performance item. It changes no API, contract, or player-visible rule. The backend is unchanged. Each mini program fix is checked here against the native app. Where the app already does the right thing, or the problem cannot happen in SwiftUI, no code changes.

| Mini program fix (r17-L07) | App status | Reason (source) |
|---|---|---|
| Move `subpackagePass/frames` and `templatedetail/art` covers/props to OSS (package headroom) | Not applicable | The app ships its own copies in `Assets.xcassets/MP` (`App/MPAssets/MPAsset.swift`). It has no 2 MB subpackage limit and does not read mini program paths. |
| Night-city "decode" effect: path updates instead of resending `chars[]` every 36 ms | Not applicable | The app has no glyph-decode text effect. SwiftUI diffs views locally and has no logic-to-render bridge to flood. |
| Prefetch `/advanced/start` on arrival or when the game row is within one screen | Already early | `ChapterStoryView` renders segments in a non-lazy `VStack` inside `ScrollView`, so the inline kit's `.task { await advanced.start() }` (`App/ChapterStoryView.swift:572`) runs when the chapter opens, not after scrolling. `PlayAdvancedCoordinator.startDurably` writes a durable "starting" marker before `/start` (`Core/PlayAdvancedRuntime.swift:481`). A parallel prefetch would bypass that marker, so none was added. |
| Keep only 1–2 full chapters in `chapterPrior` | Not applicable | The app shows one chapter per `ChapterStoryView`. It never stacks earlier chapters into the same list. |
| `storyIntro.bg`: base64 JPEG → temp file | Not applicable | There is no bridge and no data URL. Native views draw directly. |
| `pageLifetimes.hide` in kit components (stop timers, canvas loops, DeviceMotion) | Covered by the OS and SwiftUI | iOS suspends the app in the background. The views also gate audio and media on `scenePhase == .active`, for example `ChapterStoryView` `PlatformAudioHost`. |

## Open question for the owner (not changed here)

- **Timed kits start when the chapter opens.** The mini program prefetch skips kits with `advancedConfig.timer.enabled`, because `/advanced/start` sets `deadlineAt = now + duration` (`AdvancedGameRuntimeServiceImpl.deadline`). The app's inline kit `.task` starts every kit, timed ones included, as soon as the chapter opens. This behaviour was there before r17. To match the mini program, timed kits would need an explicit "start" tap. That changes player-visible behaviour, so it needs a decision.

## Verification

- No app source changed in this lane, so there is nothing new to build or test.
- This cloud container has no Swift or Xcode toolchain, so the app was not built here.
