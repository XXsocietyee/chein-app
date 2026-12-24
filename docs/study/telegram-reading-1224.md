# Telegram for iOS: how it is built and why it feels fast (reading notes, 2026-12-24)

Source read: a shallow clone of the public Telegram-iOS repository (default branch, no submodules), deleted after
reading. That code is GPL: nothing below is copied, ported or paraphrased line by line. These are descriptions in our
own words plus file paths, so someone can look up the idea and then write our own fix from our own code.
Paths are relative to that repository. Submodules were not fetched, so the Rust network engine, WebRTC, tgcalls,
TDLib headers and similar vendored trees were not read (noted where it matters).

Scope: engineering and feel of the whole app. Nothing here is a suggestion about the look of our chats or channels.

## Part 1: how it is built

### 1. Display
- Fork of Texture/AsyncDisplayKit (`submodules/AsyncDisplayKit`, ObjC) under Telegram's Swift layer `submodules/Display`;
  most screens are trees of `ASDisplayNode`s (about 930 Swift files).
- Layout is split from apply: rows and text compute sizes and line breaks as values on a background queue and hand back
  a small closure that only sets frames on the main thread (`Display/Source/TextNode.swift` `asyncLayout`, ~340 files).
- The classic list runs item layout on a user-interactive global queue through an ordered transaction queue
  (`Display/Source/ListView.swift`). Images are decoded and scaled off main via a signal + transform step
  (`Display/Source/TransformImageNode.swift`), so a row gets a ready bitmap.
- New screens use ComponentFlow (`submodules/ComponentFlow`, declarative Swift components, ~600 files).
- New list engine CoreList (`TelegramUI/Components/CoreList`) backs chat history and chat list v2; it can bake a fling
  into one Core Animation keyframe animation, so scrolling continues even if the main thread stalls (its `CLAUDE.md`).
- UIKit underneath everything (windows, text input, gestures). SwiftUI only in ~5 files (translate, a QR screen,
  a contacts piece, a rich-text editor part); not found in lists or navigation.

### 2. Data
- Store "Postbox" (`submodules/Postbox`, Swift) on SQLite + SQLCipher, WAL, shared with extensions. On the phone: chats,
  messages, peers, read states, drafts, settings, media metadata; media bytes in MediaBox (point 4).
- Screens subscribe to "views" over the store, never to the network (`Postbox/Sources/*View.swift`, `ViewTracker.swift`):
  history around an anchor, chat list, peer. First values come from disk, so content is there at once.
- Gaps are stored as "holes"; a view touching one triggers a fetch, which writes to the store first, and the view
  updates from the store (`TelegramCore/Sources/State/CLAUDE.md`).
- Server updates are applied by `AccountStateManager` as a queue of operations, each one store transaction; affected
  open views receive a diff and the list animates it (`docs/state-sync.md`). Rule there: sync retries, never gives up.
- Likely-opened chats are preloaded into the store in the background (`State/ChatHistoryPreloadManager.swift`).
- Not found: a separate in-memory screen model cache; store views play that role.

### 3. Network
- One Swift `Network` (`TelegramCore/Sources/Network/Network.swift`) over two MTProto engines: MtProtoKit in ObjC
  (`submodules/MtProtoKit`, ~110 `.m`: TCP transport, request service, keys, time fix) and a Rust engine
  (`third-party/mtproto-engine`, submodule NOT fetched; Swift wrapper `submodules/MTProtoRustEngine`). Repo notes: Rust is
  default in the main app since late 2026 with a server switch and crash-loop fallback; extensions stay on MtProtoKit.
- API types are generated Swift (`submodules/TelegramApi`). Retry: flood-wait and transport failures are re-queued with
  a delay (`MtProtoKit/Sources/MTRequestMessageService.m`); long retries go through one `retryingOnError` helper.
- Order: an outgoing message is written to the store first (visible at once, pending), then sent per chat in id order
  through collecting, uploading, waiting, sending states (`State/PendingMessageManager.swift`); uploads may start early.
- Offline: UI keeps running on the store; the title shows waiting / connecting / updating from a status signal. On
  return a "get difference" catch-up is replayed into the store and pending messages go out from the store.

### 4. Media
- MediaBox (`Postbox/Sources/MediaBox*.swift`): a file per resource written in partial ranges with a range map, so
  media plays or shows while partly downloaded; files can be encrypted at rest.
- First placeholder: each message carries a tiny inline thumbnail (header-stripped JPEG) shown blurred immediately
  (`submodules/TinyThumbnail`, `DirectMediaImageCache`); then for small sizes only the first bytes of a progressive JPEG
  are fetched, and a resized copy per width is cached for the next show (`submodules/DirectMediaImageCache`).
- Animated stickers render once into compressed frames on disk (`TelegramUI/Components/AnimationCache`); decode: FFmpeg, libwebp, libjxl, dav1d.
- Leaving the screen: media nodes have a `visibility` flag; false stops animation/autoplay and disposes the fetch,
  which cancels the download (`Chat/ChatMessageInteractiveMediaNode`).
- Cleaning: keep-time per category (private, groups, channels, stories), max cache size, per-chat exceptions
  (`SyncCore_CacheStorageSettings.swift`), run by a background evictor (`Utils/AutomaticCacheEviction.swift`); memory
  caches trimmed on warnings (`Postbox/Sources/MemoryCacheTrim.swift`); auto-download size limits per chat type and
  network (`TelegramUIPreferences/Sources/MediaAutoDownloadSettings.swift`).

### 5. Languages
- Swift: nearly all logic and UI (TelegramUI ~3,600 files, TelegramCore ~1,100, Postbox, Display, ComponentFlow).
- ObjC: AsyncDisplayKit fork, MtProtoKit, LegacyComponents (old camera/picker/editor, ~400 files), SSignalKit's older
  half (the reactive Signal library), Stripe, thin bindings (FFmpeg, Opus, WebP, mozjpeg, GZip, crypto, UIKit hooks).
- C/C++: SQLCipher (store), FFmpeg (decode), Opus/ogg (voice), libwebp/libjxl (images), dav1d/libvpx/openh264/svt-av1
  (video, mostly calls), WebRTC + tgcalls (calls; not fetched), BoringSSL/OpenSSL (crypto), libyuv (pixel formats),
  rnnoise (noise), libprisma (code highlighting), QuickJS + WAMR (message widgets), gumbo (HTML), a Lean 4 sync core
  compiled to C (`TelegramCore/SyncCore`, `third-party/lean-runtime`), TDLib headers (`third-party/td`).
- Rust: MTProto engine, wallet engine, tlottie (per build files; sources in unfetched submodules, not read).

## Part 2: how it feels, app-wide

### 6. Cold start
- Before the first screen: open the account metadata store, read presentation settings (theme, language), build the
  shared context, then the primary account's context (`TelegramUI/Sources/AppDelegate.swift`, `ApplicationContext.swift`).
- The launch screen stays until the root (tabs + chat list) reports "ready", which means its first data from the local
  store is laid out; only then is it installed, with a very short fade (AppDelegate, `isReady`). The user never sees a
  half-empty list or spinner on a normal start.
- With several accounts the primary one gets its chat list and connection first; the others open after
  (`launchPrimaryAccountContext`). First launch after an update pre-compiles graphics pipelines at utility priority.
- Put off (as read from the code order): the server catch-up runs after the cached screen is up; other accounts open
  later; cache eviction runs on a background queue. I did not trace every later task, so this list is not complete.
- Not found: a measured launch budget in code (only debug log lines of the launch-to-ready time).

### 7. Tabs, push, pop, swipe back
- Tab controllers stay alive. A tap waits for the target tab's `ready` signal, forces its display synchronously, then
  swaps with a very short scale + fade; tapping the current tab scrolls to top, long press gives a tab action; tabs can
  also be swiped between (`submodules/TabBarUI/Sources/TabBarController.swift`).
- Push/pop run on springs modelled on UIKit's own navigation springs, frame by frame, and can be re-aimed at any time
  keeping velocity (`Display/Source/NavigationTransitionSpring.swift`, `NavigationTransitionCoordinator.swift`).
- Swipe back is a pan that works from the edge and, where allowed, from the middle of the screen
  (`Display/Source/InteractiveTransitionGestureRecognizer.swift`); release finishes or cancels with the finger's
  velocity. A swipe can catch a push that is still running and drag it back; "back" mid-push reverses it
  (`Display/Source/Navigation/NavigationContainer.swift`, `catchTransitionBySwipe`). The keyboard rides along with the
  moving screen. So nothing has to finish before the user can act.

### 8. Long lists
- Rows exist only for a band around the screen: the classic list lays out a margin of a few hundred points above and
  below the visible area ahead of time (`ListView.swift`, `invisibleInset`/`preloadPages`); off-band nodes are removed.
- No UITableView-style reuse pool: an item's previous node is passed into its async layout and updated in place;
  CoreList reuses views for rows that survive a change and only re-applies when content differs (`CoreList/CLAUDE.md`).
- Chat history keeps a window of a few dozen messages around an anchor from the store; when the visible range nears an
  edge the window moves (`TelegramUI/Sources/ChatHistoryListNode.swift`). Holes fill from the network behind it.
- Media of rows about to come on screen is prefetched in the scroll direction within auto-download rules
  (`TelegramUI/Sources/InChatPrefetchManager.swift`, `PrefetchManager.swift`).
- Fast scrolling: layout is off main, a fling can play on the render server (point 1), and a touch on a moving list
  only stops it, it never taps a row (CoreList `CLAUDE.md`, "A touch that will catch never reaches a row").

### 9. Keyboard and input
- One window-level observer reads every keyboard frame change and lays the whole window out with the keyboard's own
  duration and curve, so the input bar and list move exactly with it (`Display/Source/WindowContent.swift`).
- Interactive dismissal is the window's own pan: once the finger crosses into the keyboard the keyboard window itself
  is moved to follow, and on release it hides or springs back by velocity (`WindowContent.swift` `panGestureBegan/Ended`,
  `Display/Source/KeyboardManager.swift` `updateInteractiveInputOffset`). The list's fling is suppressed on that release
  so the content does not jump (CoreList, `shouldStopScrollingOnRelease`).
- During push/pop the keyboard's left edge follows the screen on the render server (`KeyboardManager.swift`).
- Not read in depth: the rich text composer (`TelegramUI/Components/RichTextEditor`).

### 10. Haptics
- One wrapper over UIKit generators with prepare calls before likely moments (`Display/Source/HapticFeedback.swift`).
- Have one: context menu / peek opening (`ContextControllerImpl`, `PeekControllerNode`), list reorder lift and moves
  (`ListView.swift`), swipe-to-reply crossing its threshold (sticker/instant-video row nodes), slider steps, camera and
  editor controls, error on wrong codes or invalid input (with shake; `AuthorizationUI`, `PasscodeUI`), success on some
  confirmations, a few themed effects (`Chat/MessageHaptics`).
- Have none (in the code read): ordinary taps on rows and buttons, tab switches, push/pop, sending a message, scrolling,
  pull to refresh. Counts: impact ~120 call sites, error ~50, tap ~30, success ~7, warning ~3.

### 11. Animation
- Nearly every layout change goes through one transition type that is either immediate or animated with a duration and
  curve (`Display/Source/ContainedViewLayoutTransition.swift`); most uses are 0.2-0.5 s, spring or ease-in-out.
- Interruptible: navigation springs re-aim mid-flight (point 7); layer animations start from the current on-screen value
  and can be additive (`Display/Source/CAAnimationUtils.swift`); CoreList flights can be caught by a touch.
- All CA animations scale with the Simulator's slow-animations factor (debug aid, same file).
- Reduce Motion: checked in ~40 files; e.g. the expanding card push falls back to a plain slide
  (`Display/Source/NavigationExpansion.swift`), news and some message effects tone down.
- Weak phone / battery: power saving settings switch off video and GIF autoplay, sticker and emoji looping, full
  translucency and background work below a user-chosen battery level or in Low Power Mode; on devices with few CPU cores
  emoji looping and translucency default to off (`TelegramUIPreferences/Sources/MediaAutoDownloadSettings.swift`
  `EnergyUsageSettings`, `Display/Source/DeviceMetrics.swift` `Performance`).

## Part 3: ours beside it (branch `ui/batch-1222-b29`, read only)

Only what I read. Paths are in our repository. "Guess" marks what I inferred and did not confirm. No timings.

### 2. Data: what is on the phone, what fills a screen first
- No local database for messages, conversations or feeds (no SQLite/Core Data/SwiftData in `Core/`, `App/`, `CheinUI/Sources`);
  small state in UserDefaults, Keychain and per-feature journals (e.g. `Core/OfflineIdempotentWriteQueue.swift`).
- A chat keeps its messages in memory only (`CheinUI/Sources/L06Messages/U3ChatLive.swift:660-663`). `open()` sets
  `.loading` and always reads the newest page from the server (`U3ChatLive.swift:794-829`; `App/CheinDataL06MessagesLive.swift:433-446`,
  `fresh: true` replaces the in-memory history). On failure the list is emptied (`U3ChatLive.swift:825-828`).
- New messages: polling while visible, with backoff (`U3ChatLive.swift:858-870`); conversation rows reused from memory
  for a short window (`App/CheinDataL06MessagesLive.swift:377,422`).
- The conversation list holds rows in view `@State` (`L06Messages/U3ImListView.swift:22`) and fills from `reload()`
  (`U3ImListView.swift:395-418`); a failed refresh keeps rows (`:417`), a first load has none.
- The account is read from the server at launch; the cached one only when offline (`App/AppSession.swift:7311-7355`).
- For the user: each cold start and first chat open starts empty and waits for the network; offline after a relaunch
  little is shown. Telegram shows the last known screen at once.

### 4. Media
- Two loaders: `CYAsyncImage` (`App/DesignSystem/CYAsyncImage.swift`, ~119 files) and `CheinImagePipeline`
  (`CheinUI/Sources/CheinAssets/CheinImagePipeline.swift`, ~6 files). Both downsample off the main actor with ImageIO thumbnails and keep decoded bitmaps in `NSCache` with cost limits
  (`CheinImagePipeline.swift:35-52,79,235-242`; `App/DesignSystem/CYDecodedImageCache.swift:16,22`); both share one
  load per URL. `CYAsyncImage` uses one default size for every caller unless given one (`CYAsyncImage.swift:13`) and
  refuses bodies over a byte ceiling (`:15`).
- Disk cache: only the system `URLCache.shared` behind `URLSession.shared`; I found no place that sizes it or cleans it.
  `Core/ImageAndVideoDiskCacheBudgetAudit.swift` states memory/disk budgets, but nothing outside that file uses it.
- First placeholder: the caller's placeholder view; no inline tiny thumbnail or blur preview in message or feed media.
- Leaving the screen: `CheinImagePipeline` cancels the download when the last viewer leaves (`CheinImagePipeline.swift:124-132`).
  `CYAsyncImage` awaits an unstructured `Task` (`CYAsyncImage.swift:19,32`), so as I read it the download and decode go
  on after the row is gone (the result still lands in the cache).
- For the user: photos pop in from a blank placeholder; on fast scrolls `CYAsyncImage` keeps loading passed rows (size of effect: guess).

### 6. Cold start
- `QuestifyApp.init` keeps a short critical path and pushes Live Activities, plan-activity observation and the city
  island model to the next main turn after the first frame (`App/QuestifyApp.swift:11-30`, `App/ColdStartAfterFirstFrame.swift:23-45`).
  A signpost and MetricKit report the launch (`QuestifyApp.swift:14-15,46`).
- `AppSessionContainer` builds the whole `AppSession` synchronously when the root state object is created
  (`QuestifyApp.swift:9,68-95`; `App/AppSession.swift:7124`, an init of ~175 lines). Guess: this sits on the first-frame path.
- `session.bootstrap()` runs as a `.task` on the root (`QuestifyApp.swift:390`): Keychain read, then a network read of
  the account (`AppSession.swift:7335-7336`). Until it finishes, home sections answer `.loading`
  (`App/CheinDataL01FrameLive.swift:291-306`), then each section reads the feed from the network.
- For the user: the first screen appears quickly, but home stays in loading for two round trips (account, then feed);
  Telegram instead holds the launch screen only until the cached content is laid out, then catches up behind it.

### 8. Long lists
- Chat: `ScrollView` + `LazyVStack` over all loaded messages (`L06Messages/ChatView.swift:319-345`). Lazy creation,
  but no recycling and no unloading of rows already built (SwiftUI behaviour, not our code).
- Older messages come only from a "Load earlier messages" button (`ChatView.swift:445-463`, `ChatLive.swift:49-55`,
  which keeps the top row in place); I found no automatic load when scrolling near the top.
- Conversation list: SwiftUI `List` (`U3ImListView.swift:174-189`), so UIKit cell reuse underneath.
- Prefetch: the post feed warms the next three cards' photos as a card appears (`L01Frame/L01PostFeed.swift:308,316-319`);
  I found no other caller of `prefetch` (chat, clubs, discover lists do not prefetch).
- `CYAsyncImage` rows show a cached bitmap on the first frame, so scrolling back does not flash (`CYAsyncImage.swift:77-82`).
- For the user: long chats need taps to go back in time, and outside the feed images start loading only when a row is
  already on screen. Telegram moves its window and prefetches in the scroll direction ahead of the finger.

## What I did not find or could not read
- Telegram's Rust network engine, WebRTC/tgcalls and other submodules (not fetched). No speed numbers on either side.
- In our code I did not read every L01-L21 list; points 4 and 8 cover the shared loaders and the chat, IM list and feed.
