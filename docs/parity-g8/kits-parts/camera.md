## Camera group (G8-kits): photocheck · scan · album · album-glass · objectcard · spin-card · cy-illus · journey-check · hidden · media-denied

MP truth: `chengyinhub-xcx/pages/playkit/components/<name>/index.{wxml,wxss,js}` on `origin/feature/wave2-integrated-1130`.
The path compared is the native r2 shell (`NativeR2Flags.games`). Stage frame, skin colours and the 通过 / 失败 overlay belong to the shell (lead section).
Strings: `tools/add_parity_g8_kits_camera_localizations.py`. Kit colours: `App/DesignSystem/CYCameraKitPalette.swift`; stage-skin tones (`CameraSkinSub`) read the lead's `nativeGameSkin`.

### playkit-photocheck (+ utils/media-denied.js)
App: `App/NativeR2/Games/CameraKits.swift` (`cameraOrdinaryPhotoCheck`, `CameraPhotoInput`, `CameraPhotoPlaceholder`), `App/PlayKitCameraPresentation.swift` (`PlayKitViewfinderFrame`), `App/PlayNativeDeviceProvider.swift` (system camera sheet), `Core/PlayKitCameraContracts.swift` (`PlayKitPhotoFrame.title`).

| MP | App | verdict |
|---|---|---|
| kicker `title \|\| '拍一张'` (index.wxml:5) | shell eyebrow `playkit.photo.kicker` / title | SAME |
| `pc__note` shotNote, body in `--sub` (wxml:6, wxss `.pc__note`) | was `.headline` ink → body in skin sub (`CameraSkinSub`) | FIX fixed |
| `pc__frame`: pending shot, else last photo, else dashed frame + camera icon on `--soft` (wxml:8-16) | last photo hidden while a fresh shot is pending (that shot shows in the capture section); empty → `CameraPhotoPlaceholder` (dashed, skin soft, camera glyph) | FIX fixed (was: no empty frame, both photos at once) |
| verdict ladder 这次没能审，先往下走 / 这次没能审，再拍一张 / 没拍照，已继续 / 已记录 / 机会用完了，这张先算过 / 这张过了 / 还差一点，再拍一张 (js:186-208) | `cameraPhotoVerdict` same order and copy | SAME |
| verdict colours `--ok` status-success, `--no` status-danger, none `--sub` (wxss `.pc__verdict*`) | was green / orange / secondary → `CameraVerdictTone` (#22C55E / #E5484D / skin sub); icons added | FIX fixed |
| `uploadFail` 上传失败，请重拍 / 提交失败，照片已保留 (js:168) | same copy in the capture section footer | NATIVE-EQUIVALENT (Form footer under the controls it explains) |
| uploadFail colour `pc__verdict--no` (wxml:19) | was default → `CYColor.dangerText` | FIX fixed |
| `pc__reason` lastReason via `tidyText` (wxml:20, js:191/207) | `cameraPhotoReason` (`PlayKitTerminalProjection.tidy`) | SAME |
| 照片已核验 only when `photoVerified` (wxml:21) | `playkit.photo.verified` | SAME |
| rewardNote XP_BADGE_ONLY (wxml:22) | `playkit.rewardNote.xpBadgeOnly` | SAME |
| 还能重拍 N 次 only with no verdict / reason / uploadFail, not record-only (wxml:23, js:217) | was missing the uploadFail condition → `!cameraPhotoUploadFailed` | FIX fixed |
| `pc__card` spin card when passed + card (inline CARD fallback, wxml:28-34) | `CameraObjectCardRevealView(inline: true)` (see objectcard / spin-card) | SAME |
| main button 拍一张 / 再拍一张 / 这一张已定 / 提交这张 / 重新提交 / 审核中… / 保存中… / 看一眼… (wxml:37-40) | `playkit.photo.capture` / `.again` / `.locked` / `nativeR2.gamesB.camera.uploadSubmit` / `.resubmit` / `.judging` / `.saving` / `.working` | SAME |
| `wx.chooseMedia` camera + album in one system sheet (js:257) | 拍一张 (system camera) + 选择照片 (PHPicker) side by side | NATIVE-EQUIVALENT (two system pickers; PHPicker needs no library permission) |
| — (MP uploads on 提交这张) | camera purpose dialog + 上传这张照片？ review | NATIVE-EQUIVALENT (iOS privacy disclosure before camera / upload) |
| 重拍 text button (wxml:41) | `nativeR2.gamesB.camera.retake` 重拍 bordered | SAME |
| 不拍照，继续 + modal 不拍照，继续？/ 这一站不留照片，直接往下走。/ 继续 / 再试试拍照 (wxml:43, js:290-296) | `playkit.photo.continueWithout` + `.skipConfirm.*` alert | SAME |
| media-denied 打开相机和相册 / 去设置 / 取消 (media-denied.js:4-9) | `ContentUnavailableView` 打开相机和相册 + 去设置 | SAME |
| media-denied content 点右上角「···」→「设置」… (media-denied.js:6) | 在设置里打开相机，或从相册选一张 | NATIVE-EQUIVALENT (iOS Settings path; WeChat menu does not exist) |
| `pcv` outline at `frameOpacity` (wxml:53-55) | `PlayKitViewfinderFrame` overlay on the system camera, same opacity | SAME |
| `pcv__tip` 「{title \|\| 这一景} —— 把它套进轮廓里」 (wxml:56) | was missing → glass pill on the viewfinder (`playkit.photo.frameTip %@` / `.frameTip.scene`) | FIX fixed |
| shutter / 退出取景 / toasts 这张没拍上，再按一次 · 相机拍不出来… · 取景器无法打开… · 没拿到照片 (wxml:57-61, js:317-346) | system camera shutter / Cancel; failures through `PlayExperienceIssueView` | NATIVE-EQUIVALENT (UIImagePickerController controls) |
| — | app-only 第 n/3 步 footer | FIX fixed (removed; not in MP) |
| stage skin qadark (wxml:3) | shell skin | SAME (shell skin, lead) |

SAME 12 · NATIVE-EQUIVALENT 5 · FIX fixed 7 · FIX blocked 0

### playkit-scan
App: `CameraKits.swift` (`CameraScanInput`, `cameraScanForm`, `CameraScanBubble`), `NativeGameScreenHost.swift` (title / aim / match note, shared, unchanged), `PlayKitCameraPresentation.swift` (`PlayKitCameraOverlayButton`), `App/PlayKitSpatialRevealView.swift`, `PlayKitSpatialAssets.swift`, `PlayKitGLBAssets.swift`.

| MP | App | verdict |
|---|---|---|
| `sc__q` title, default 扫描这一站的二维码 (wxml:9, js:20) | host title / `playkit.scan.title` | SAME |
| `sc__sub` 仅确认这一站的任务码 (wxml:11) | `playkit.scan.matchNote` | SAME |
| square frame with corner brackets + scan line, tap = `wx.scanCode` (wxml:17-26) | 扫一扫 button → VisionKit `DataScannerViewController` (still-photo + Vision fallback) | NATIVE-EQUIVALENT (system live scanner) |
| scanned code goes straight to SUBMIT_SCAN; same code retried after 6 s (js:140-176) | auto-submit on code + 扫到了，提交看看。/ 提交 kept for re-sending the same code | NATIVE-EQUIVALENT (VisionKit returns the same code again without an onChange; the button is the retry) |
| 语音 bubble: play/pause, 7-bar wave, N″ (wxml:29-38) | `PlatformAudioHost` + N″ | NATIVE-EQUIVALENT (system audio control) |
| 语音 reply as `sc__sub` small grey (wxml:39) | was headline → footnote secondary centred | FIX fixed |
| 图片 picture or 扫完给的那张图 (wxml:42-45) | `artwork` / `playkit.scan.imagePending` | SAME |
| 图片 / 文字 reply in the white bubble, black text (wxml:46,112; wxss `.sc__bub`) | was plain headline in stage ink → `CameraScanBubble` white / black, 14 pt radius | FIX fixed |
| 显形 pill: title, 对准这一站的码, match note (wxml:66-70) | host title + `playkit.scan.aim` + match note | SAME |
| 显形 overlay floats in over the live camera after the scan (wxml:74-77) | `PlayKitCameraOverlayButton` auto-opens the camera overlay when camera access is already granted; reply in the bubble | NATIVE-EQUIVALENT (camera opens only after an explicit purpose when not yet authorised) |
| `sc__camoff` 相机没开成。用微信扫一扫这一站照样能过。 + 去设置 + 用微信扫一扫 (wxml:79-86) | 相机没开成。 + issue + 去设置; 扫一扫 above retries | NATIVE-EQUIVALENT (no WeChat 扫一扫 on iOS) |
| AR pill 对着地面慢慢移动手机 / 点一下屏幕，把它放在这儿 / 对准这张图 + marker image + 看不到？改成叠图 (ar-gate.js:28-31, wxml:100-107) | same keys in `PlayKitSpatialSurfaceHost` | SAME |
| AR pill title `titleText` (wxml:103) | nav title was 空间显形 → the scan title (default 扫描这一站的二维码) | FIX fixed |
| AR 15 s give-up (js:22) | `.task` 15 s fallback | SAME |
| AR starts automatically (js:196-210) | 打开空间视图 + purpose dialog | NATIVE-EQUIVALENT (ARKit camera only after a stated purpose) |
| toast 没读到码 (js:153) | VisionKit never returns an empty code | NATIVE-EQUIVALENT |

SAME 6 · NATIVE-EQUIVALENT 7 · FIX fixed 3 · FIX blocked 0

### playkit-album
App: `CameraKits.swift` (`CameraAlbumView`), host `App/PlayAdvancedView.swift` (album sheet, CTA flow, unchanged), `App/PlayAreaPopupCloseSurfaces.swift` (`PlayKitAlbumRetryModal`), `CYCameraKitPalette`. `App/PlayKitAlbumView.swift` is the flag-off fallback only.

| MP | App | verdict |
|---|---|---|
| title `title \|\| '相册'` (wxml:6) | same | SAME |
| glass ring (wxml:7) | see album-glass | NATIVE-EQUIVALENT |
| count `n / N` (wxml:8) | same, monospaced | SAME |
| photo line, then 照片已提交，相册仅供查看，不能再更换 (wxml:11-12) | same order and copy | SAME |
| status lines 照片审核中 / 照片未通过审核 / 网络或服务暂时异常… / 这张照片没能上传，请重新选择照片 (wxml:14-17) | `PlayKitAlbumUploadState.lineKey` | SAME |
| CTA ladder 查看/重试审核 / 重试上传这张照片 / 重新提交照片 / 重新选择照片 / 拍照或选择照片完成相册 (wxml:19) | `ctaKey` | SAME |
| 重新选择照片 second action (wxml:20) | `offersReselect` | SAME |
| review modal 查看/重试审核 copy (js:59) | `PlayKitAlbumRetryModal` | SAME |
| chooseMedia camera + album (js:73) | confirmationDialog 拍照 / 从相册选择 | NATIVE-EQUIVALENT (action sheet) |
| auto-close 1.2 s after finishing while open > 0.5 s (js:40-46) | same in `.onChange(of: projection.done)` | SAME |
| background `--alb-bg` #F4F4F6, ink #1C1C1E, sub ink@.45; in theme look bg / ink / mute (wxss:1-27, look-tokens.wxss:16) | was the game domain page colour → `CYCameraKitPalette.albumBg/Ink/Sub(look)`, light scheme outside a theme | FIX fixed |
| CTA dark ink capsule with bg text (wxss `.album__cta`) | was accent `.borderedProminent` → ink-tinted capsule, bg text | FIX fixed |
| 收起相册 dark capsule; ghost ink outline while the CTA shows (wxss `.album__back*`) | was always `.bordered` → prominent ink capsule / ink-outlined capsule | FIX fixed |
| edge swipe back (wxml:3-5) | sheet swipe-down / Back | NATIVE-EQUIVALENT |

SAME 8 · NATIVE-EQUIVALENT 3 · FIX fixed 3 · FIX blocked 0

### album-glass (+ utils/album-lens.js)
App: `CameraAlbumView` pager.

| MP | App | verdict |
|---|---|---|
| canvas ring, cards turn 120°/step, curved-glass chromatic edges (album-lens.js:13-76) | `TabView(.page)` one-up pager | NATIVE-EQUIVALENT (system pager; no per-frame canvas, respects Reduce Motion) |
| ring wraps (album-lens.js:17-21, index.js:228) | side taps and VoiceOver adjust wrap | SAME |
| tap left / right side switches (wxml:4) | `SpatialTapGesture` left 30% / right 70% | SAME |
| aria 相册，左右滑动或轻点两侧切换 (wxml:4) | `playkit.album.carousel` + value 第 n 张，共 N 张 | SAME |

SAME 3 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### playkit-objectcard
App: `CameraKits.swift` (`cameraObjectCardForm`, `CameraObjectCardProcessingSection`, `CameraObjectCardRevealView`), bottom pill in `NativeGameKitsB.swift` (`nativeKitSubmitB` `.photoCheck`), `App/ObjectCardViews.swift` (`ObjectCardArtwork`).

| MP | App | verdict |
|---|---|---|
| cam head 把物品放进框里 + hints 居中 / 明亮 / 清晰 (wxml:9-14, js:150) | section header `playCard.frameHint` + footer `playCard.tips` | SAME |
| live camera + album square + shutter + close (wxml:18-36) | 拍一张 / 选择照片 system pickers; shell 退出 | NATIVE-EQUIVALENT |
| 相机无法打开，可以从相册选一张 (wxml:20, js:190) | denied state with 选择照片 | NATIVE-EQUIVALENT |
| 处理中… · 背景越干净，效果越好, spinner (js:198) | `CameraObjectCardProcessingSection` | SAME |
| 45 s 这次没等到结果，再拍一次 (js:203) | same timeout and copy | SAME |
| retry 还差一点，再拍一张 + lastReason (js:231) | photocheck verdict + reason under the frame hint | SAME |
| notes 这张过了 / 这次没能审，先往下走 / 机会用完了 + 这张先算过 (js:126-242) | same three notes | SAME |
| 成功！ then info form 名称 · 分类 · 物品信息 · 地点 · 已收进藏品册 (· 3D 生成中…) (wxml:48-68) | GroupBox 成功！ + same rows + footer | SAME |
| dissolve particles / object lift (js:252-349) | fade + success haptic | NATIVE-EQUIVALENT (no particle canvas; Reduce Motion safe) |
| pill 保存 on a fresh reveal, 完成 on revisit, 继续 under a note (js:242-248) | was 完成 → 保存 (the app's receipt only exists for this submission), 继续 under a note | FIX fixed |
| revisit with a card from state (js:123) | the state refresh carries no card (`PlayObjectCardReceiptCache` only accepts the submission's receipt) → 这张过了 note | FIX blocked (backend contract: no card on read-back) |
| preview toast 试玩只看样子，不拍照也不判定 (js:156) | no editor preview in the player app | NATIVE-EQUIVALENT (N/A) |

SAME 6 · NATIVE-EQUIVALENT 4 · FIX fixed 1 · FIX blocked 1

### cy/spin-card
App: `CameraObjectCardRevealView(inline: true)`, `CardTiltReader`, `ObjectCardArtwork`.

| MP | App | verdict |
|---|---|---|
| card face photo, title + caption on the card (wxml:13-28) | was caption only (title in a 名称 form row) → title headline + caption under the artwork, no form inline | FIX fixed |
| inline head = photocheck verdict 这张过了 (photocheck wxml:18) | GroupBox label was 成功！ → 这张过了 in success colour | FIX fixed |
| broken 这张卡 / 照片没读出来 (wxml:20-23) | `brokenTitle` → `playCard.thisCard` / `playCard.photoUnreadable` | SAME |
| drag 30 px per frame, N frames (js:171) | `DragGesture` 30 pt per frame + previous / next buttons + n / N | SAME (buttons are the VoiceOver / 44 pt path) |
| hint 拖动转一圈 only with >1 frame; 加载中 while preloading (wxml:40-41) | `playCard.dragHint` only with frames; per-frame loading in `ObjectCardArtwork` | NATIVE-EQUIVALENT |
| single frame follows tilt (js) | `CardTiltReader` ±11°, off under Reduce Motion | SAME |
| foil / sheen layers (wxml:17-18) | none | NATIVE-EQUIVALENT (decorative; no motion layer) |
| aria 立体藏品卡 {title} (wxml:6) | `playCard.spinLabel %@` | SAME |
| 已收进藏品册 (· 3D 生成中，稍后在藏品册里转着看) (photocheck wxml:33) | footer `playCard.saved` / `.savedGenerating` | SAME |

SAME 5 · NATIVE-EQUIVALENT 2 · FIX fixed 2 · FIX blocked 0

### cy-illus
No camera-group kit renders it. MP users: `playkit-accusation` (answer group), `play-verdict`, `chapter-flip`, `play-stage.wxml`, `theme-backpack.wxml` (shell / lead / story).

| MP | App | verdict |
|---|---|---|
| decorative style-B illustration, `aria-hidden`, enter + idle motion, Reduce Motion = final state (index.js:1-30, index.wxml:1) | not used by any camera kit; owners draw their own art | NATIVE-EQUIVALENT (N/A to this group; see answer group / lead for its users) |

SAME 0 · NATIVE-EQUIVALENT 1 · FIX fixed 0 · FIX blocked 0

### playkit-journey-check
Renders outside the kit shell: story list via `App/PlayExperienceView.swift:1664` → `ChanceJourneyCheckView` in `App/NativeR2/Games/ChanceKits.swift` (shared with the chance lane; four surgical edits). `App/PlayJourneyContentViews.swift` is the flag-off fallback.

| MP | App | verdict |
|---|---|---|
| kicker 检定 · {skill} / 检定 (wxml:7) | `journey.check.kicker %@` / `.kickerPlain` | SAME |
| tiers 简单 / 标准 / 困难, chosen lit (wxml:9-13) | three Labels, checkmark + tint on the chosen one | NATIVE-EQUIVALENT |
| tags 优势 / 劣势 (wxml:14-17) | same copy | SAME |
| tag colours success / danger (wxss:27-28) | was default → success / danger | FIX fixed |
| DC track 1-20 (wxml:20-26) | `Gauge` + 达成值 T，难度 D label | NATIVE-EQUIVALENT |
| D20 canvas, hidden once settled (wxml:30-33) | `DiceD20CanvasView` until the total, gone when settled | SAME |
| 条件修正 rows 生效 / 未生效 ±n before the roll (wxml:36-44) | `journey.mods.title` section, problem mods only before a receipt | SAME |
| 检定明细已隐藏 (wxml:48) | `journey.detailsHidden` | SAME |
| total, 两颗取 K · 达成值 T · 难度 D (wxml:52-55) | `journey.summary.two/one` | SAME |
| nat tag 天然 20 (gold #F2C14E) / 天然 1 · 手滑了 (sub) (wxml:54, wxss:92-93) | was plain → bold, gold for CRIT, secondary otherwise | FIX fixed (colour) |
| 过线 N 点 / 正好过线 / 差 N 点 (js:32) | `journey.margin.*` | SAME |
| margin colour `jc__verdict--ok/--no` (wxss:101-102) | was default → success / danger | FIX fixed |
| breakdown rows / applied mods (wxml:59-70) | breakdown section / mods section | SAME |
| 还剩幸运，可以重掷一次 (wxml:71; r5 copy unused in the kit shell, r5=false) | `journey.rerollHint` | SAME |
| 判定中 while pending (wxml:72) | `journey.working` 请稍候… progress | NATIVE-EQUIVALENT (ProgressView) |
| settle 过线了 / 没过线 big, ok / no colour (wxml:77, wxss:100-102) | was headline default → title2 black weight, success / danger | FIX fixed |
| text, 代价 · label, 生命 N, 幸运 N, 力竭了，先找地方休整 (wxml:78-84) | text, 代价 row, hp / luck rows, exhausted | SAME |
| 查询原检定结果 (wxml:90) | `journey.recover` | SAME |
| 按住摇骰，松手掷出 / 摇……松手掷出 / 骰子在转 (wxml:91-96) | 掷骰 tap + shake; 骰子在转 progress | NATIVE-EQUIVALENT (one tap is the system primary action) |
| 重掷 + 判定 (wxml:97-102) | same buttons | SAME |
| 继续 on the settle screen (wxml:105) | `journey.continue` only when settled (or actions unavailable) | SAME |

SAME 13 · NATIVE-EQUIVALENT 4 · FIX fixed 4 · FIX blocked 0

### playkit-hidden
App: `App/NativeR2/Games/NativeGameKitsB.swift` (`nativeHiddenObjectB`, `hiddenFoundDots`); verdict line 全找到了 in `NativeGameVerdictLine` (lead).

| MP | App | verdict |
|---|---|---|
| title (wxml:5) | shell title | SAME |
| scene, image aspect-fit, tap → point % (wxml:7-13, js containFrame) | fitted image, `SpatialTapGesture` → `imagePoint` | SAME |
| aria 在图上点中藏起来的目标 (wxml:9) | was 在图里找一找 → `playkit.hidden.sceneTarget` (hint kept) | FIX fixed |
| empty scene: drawn picture placeholder on #0D0D10 (wxml:16-18) | 寻物图还在路上 empty state / skeleton | NATIVE-EQUIVALENT (ContentUnavailableView) |
| found dot: solid 14 px status-success + 64 px ring flash (wxss `.hd__dot`) | was 28 pt white-stroked green@.6 → solid 14 pt #22C55E | FIX fixed |
| chips, found ones with success border (wxml:26-28) | rows with checkmark, found in green + selected trait | NATIVE-EQUIVALENT (list rows) |
| — | section header 要找的东西 | NATIVE-EQUIVALENT (Form header for VoiceOver structure) |
| `hd__prog` n / total, label size, `--sub` (wxml:29, wxss:51) | was headline ink → footnote in skin sub | FIX fixed |
| `stage.win('全找到了')` under 通过 (js:64,83) | was an extra in-kit label → removed; the shell verdict line draws it | FIX fixed |
| skin `hidden` (wxml:1) | shell skin | SAME (shell skin, lead) |

SAME 3 · NATIVE-EQUIVALENT 3 · FIX fixed 4 · FIX blocked 0

### Group summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| playkit-photocheck (+ media-denied) | 12 | 5 | 7 | 0 |
| playkit-scan | 6 | 7 | 3 | 0 |
| playkit-album | 8 | 3 | 3 | 0 |
| album-glass (+ album-lens) | 3 | 1 | 0 | 0 |
| playkit-objectcard | 6 | 4 | 1 | 1 |
| cy/spin-card | 5 | 2 | 2 | 0 |
| cy-illus | 0 | 1 | 0 | 0 |
| playkit-journey-check | 13 | 4 | 4 | 0 |
| playkit-hidden | 3 | 3 | 4 | 0 |
| **total** | 56 | 30 | 24 | 1 |
