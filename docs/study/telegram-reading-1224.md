# Telegram for iOS: how it is built and why it feels fast (reading notes, 2026-12-24)

Source read: a shallow clone of the public Telegram-iOS repository (default branch, no submodules), deleted after
reading. That code is GPL: nothing below is copied, ported or paraphrased line by line. These are descriptions in our
own words plus file paths, so someone can look up the idea and then write our own fix from our own code.
Paths are relative to that repository. Submodules were not fetched, so the Rust network engine, WebRTC, tgcalls,
TDLib headers and similar vendored trees were not read (noted where it matters).

Scope: engineering and feel of the whole app. Nothing here is a suggestion about the look of our chats or channels.

## Part 1: how it is built

### 1. Display
- Built on a fork of Texture/AsyncDisplayKit (`submodules/AsyncDisplayKit`, Objective-C) plus Telegram's own Swift
  layer on top (`submodules/Display`). Almost every screen is a tree of `ASDisplayNode`s (about 930 Swift files use them).
- Measuring text and rows is split from applying it: rows and text nodes expose an "async layout" function that
  computes sizes and line breaks as plain values on a background queue, and returns a small closure that only sets
  frames on the main thread (`Display/Source/TextNode.swift`, `asyncLayout`; same pattern in about 340 files).
- The classic list (`Display/Source/ListView.swift`) runs item layout on a global user-interactive queue and keeps a
  transaction queue so updates apply in order; only the final "apply" touches the main thread.
- Images are decoded and drawn into the right size off the main thread through a signal plus a "transform" step
  (`Display/Source/TransformImageNode.swift`), so a row receives a ready bitmap.
- A newer declarative layer, ComponentFlow (`submodules/ComponentFlow`, Swift, React-like: a component describes
  state, a view applies it), is used by most new screens (about 600 files).
- A newer list engine, CoreList (`submodules/TelegramUI/Components/CoreList`), now backs the chat history and the chat
  list (chat list v2 default since late 2026). It can hand a fling to Core Animation as one baked keyframe animation,
  so scrolling keeps moving on the render server even if the main thread stalls (`CoreList/CLAUDE.md`, "Scroll-engine seam").
- UIKit sits underneath everything (windows, text input, gestures). SwiftUI appears in only a handful of files
  (translation screen, a QR screen, one contacts piece, a rich-text editor part). Not found: SwiftUI in lists or navigation.

### 2. Data
- Local store "Postbox" (`submodules/Postbox`, Swift) on SQLite with SQLCipher encryption, WAL mode, shared with the
  app extensions (`submodules/sqlcipher`, `Postbox/CLAUDE.md`). It keeps chats, messages, peers, read states, drafts,
  settings and media metadata on the phone; media bytes live in a separate file store (MediaBox, point 4).
- Screens never ask the network directly. They subscribe to "views" over the store (`Postbox/Sources/*View.swift`,
  `ViewTracker.swift`): a message-history view around an anchor, a chat-list view, a peer view. The first values come
  from disk, so a chat or the chat list shows its last known content at once.
- Missing ranges are stored as "holes". A view that touches a hole triggers a fetch; the fetch writes messages into the
  store first and only then the view updates (`TelegramCore/Sources/State/CLAUDE.md`, "A history fill stores before it resolves").
- Server updates are applied by `AccountStateManager` as one queue of operations, each replayed in one store
  transaction; after a transaction every open view affected gets a diff and the UI animates it
  (`TelegramCore/Sources/State/`, `docs/state-sync.md`). Their rule: sync never gives up, it retries with backoff.
- Chats likely to be opened are preloaded into the store in the background (`State/ChatHistoryPreloadManager.swift`).
- Not found in the parts read: a separate in-memory model cache for screens; the store and its views play that role.

### 3. Network
- Two interchangeable MTProto engines behind one Swift `Network` (`TelegramCore/Sources/Network/Network.swift`):
  MtProtoKit in Objective-C (`submodules/MtProtoKit`, about 110 `.m` files: TCP transport, request service, auth keys,
  time fix) and a newer engine in Rust (`third-party/mtproto-engine`, a submodule I did not fetch) with a Swift wrapper
  `submodules/MTProtoRustEngine`. The repo notes say Rust is the default in the main app since late 2026, with a
  server switch and a crash-loop fallback to MtProtoKit; extensions stay on MtProtoKit. I checked the wrapper's Swift
  files and the build rule; I could not read the Rust code itself.
- API types are generated Swift (`submodules/TelegramApi`); only TelegramCore may use them.
- Retry: requests that fail with flood-wait or transport errors are re-queued with a delay
  (`MtProtoKit/Sources/MTRequestMessageService.m`); long-running retries go through one helper (`retryingOnError`).
- Order: outgoing messages are written to the store first (they appear at once with a pending state), then the
  pending-message manager walks them per chat in id order through states such as collecting info, uploading, waiting
  to be sent, sending (`TelegramCore/Sources/State/PendingMessageManager.swift`). Media uploads can start early
  (pre-upload) while sends stay ordered.
- Offline: the UI keeps working from the store; the title shows "Waiting for network / Connecting / Updating"
  from a connection status signal (`Network.swift`, `AccountViewTracker.swift`). On return the account runs a
  "get difference" catch-up and replays it into the store; pending messages are resent from the store.

### 4. Media
- Disk store MediaBox (`Postbox/Sources/MediaBox*.swift`): one file per resource, written in partial ranges with a range
  map, so a video or a big photo can be shown while only part of it is downloaded; files can be encrypted at rest.
- First placeholder: messages carry a tiny inline thumbnail (a few hundred bytes, a JPEG with its fixed header removed)
  that is restored and blurred instantly (`submodules/TinyThumbnail`, `DirectMediaImageCache.blurredImmediateThumbnail`).
  So a photo never starts as an empty box.
- Progressive photos: for small sizes only the first bytes of a progressive JPEG are fetched, then a resized copy per
  target width is cached so the next display is a plain file read (`submodules/DirectMediaImageCache`).
- Animated stickers and emoji: frames are rendered once and kept compressed on disk (`TelegramUI/Components/AnimationCache`,
  with a C++ DCT codec under `ImageDCT`), so replaying costs little CPU. Lottie via `submodules/tlottie` / `LottieBinding`.
- Decoding: FFmpeg (`submodules/ffmpeg`, C) for video, GIF and audio in software, libwebp, libjxl, dav1d for AV1, mozjpeg for encoding.
- Leaving the screen: media nodes have a visibility flag; when false, animations and autoplay stop and fetch
  subscriptions are disposed, which cancels the download (`ChatMessageInteractiveMediaNode.swift`, `visibility`).
- Cleaning: per-category keep-time for private chats, groups, channels and stories plus a maximum cache size and
  per-chat exceptions (`TelegramCore/Sources/SyncCore/SyncCore_CacheStorageSettings.swift`), applied by a background-priority
  evictor (`TelegramCore/Sources/Utils/AutomaticCacheEviction.swift`); Settings has a storage usage screen. Memory caches
  are trimmed on memory warnings (`Postbox/Sources/MemoryCacheTrim.swift`). Auto-download has size limits per chat type
  and per network (`TelegramUIPreferences/Sources/MediaAutoDownloadSettings.swift`).

### 5. Languages and what each low-level part is for
- Swift: almost all app logic and UI (TelegramUI alone has about 3,600 Swift files; TelegramCore about 1,100; Postbox).
- Objective-C: the AsyncDisplayKit fork, MtProtoKit (network), LegacyComponents (older camera/picker/editor screens,
  about 400 files), SSignalKit's original half (the reactive Signal library; the Swift half is used everywhere), Stripe,
  small bindings (FFmpeg, Opus, WebP, mozjpeg, GZip, Crc32, crypto helpers, UIKit runtime hooks).
- C / C++ and what for: SQLCipher (store), FFmpeg (media decode), Opus/ogg/opusfile (voice messages), libwebp, libjxl,
  dav1d/libvpx/openh264/svt-av1 (video codecs, mostly calls), WebRTC and tgcalls (calls; submodule not read), BoringSSL
  and OpenSSL (crypto), libyuv (pixel format conversion), rnnoise (noise reduction), libprisma (code block highlighting),
  QuickJS and WAMR (message widgets runtime), gumbo (HTML parsing), a Lean 4 sync core compiled to C
  (`TelegramCore/SyncCore`, `third-party/lean-runtime`), TDLib headers (`third-party/td`, submodule).
- Rust: the new MTProto engine, the wallet engine, tlottie (by the build notes; Rust sources are in submodules I did not fetch).
