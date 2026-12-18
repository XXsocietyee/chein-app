# onb-stamp native (local-only, option A) — report, 2026-12-18

Branch `native/onb-stamp` (pushed). Done by a cloud agent: no Mac, no simulator. See "Compile" below.

## What changed
| commit | what |
|---|---|
| `c099d7082` (earlier) | `OnbStampFrame.swift`: stamp-camera geometry from the mini-program `layout.js` / `crop.js` + tests |
| `a1ce7d924` | `OnbStampPhoto.swift`: `OnbStampRender` (upright → `crop.js` cover-crop of the 4:5 frame → new sRGB bitmap → JPEG with no metadata, max 1600 px wide), `OnbStampStore` (Application Support/OnbStamp/first-stamp.jpg, atomic, file protection), `OnbStampPhotos` (add-only Photos access, asked only when the player turns it on), `OnbStampCameraAccess` + `OnbStampCameraPicker` (system camera, same pattern as L04/L05). Tests `OnbStampPhotoTests.swift` |
| `055691bc4` | `Onboarding.swift`: `L01OnbStampCamera` and the hook in `OnbStampPage` |
| `c921c75e2` | `"onb-stamp"` added to `CheinSessionPage.nativeWhenLive` (only that set touched in CheinRoute.swift); Catalog comment; route test |

## The flow in the real app (`cheinLoginHost == .host`)
1. onb-location → **onb-stamp** shows the stamp camera laid out by `OnbStampGeometry` (copied from the mini-program
   `stamp-camera` wxml/wxss: #08090B ground with a 62 % black dim, black viewfinder card radius 22 with shadow 0 18 44,
   32 pt half-black ✕ at `backL/backT`, 62 pt white shutter with a 4 pt 45 % white rim, crop % label (`cropScaleLabel`),
   prototype hint "邮票比例 4 : 5 · 双指缩放", pinch changes the frame ratio with the `index.js` damping).
2. Shutter → system camera (full screen). Camera denied → "相机没有打开 / 需要相机权限才能拍邮票 / 去设置里开启";
   no camera (simulator) → "相机没能启动". Both offer **从相册选一张** (PhotosPicker, no library permission needed).
3. The photo is cut with the frame that was on screen (`OnbStampRender.stamp`), shown in the card with the white flash.
   Review row at `reviewT`: 重拍 / **存到这台手机**, a switch **同时存到系统相册** (off by default), and
   "照片只存在这台手机上，不会上传。".
4. Save: write the JPEG locally; if that fails → in-card banner "没有存进去 / 照片还在，再试一次" + 重试.
   If the switch is on → add-only Photos request (existing `NSPhotoLibraryAddUsageDescription`) and save; denied / failed
   only toast, the local copy stays. Then the prototype 落印 ceremony plays → `stamp-done` passport → 去漫游 / 保存到账号
   (unchanged onboarding continuation).
5. "先不拍，直接盖印" under the card falls back to the prototype hold-to-seal screen (same ceremony afterwards).

Previews and the review host (`.preview` / `.unavailable`) keep the prototype states (`normal`, `stamp-approx`,
`stamp-manual`, `stamp-done`) unchanged; no new `CheinPageSpec` states were added.

Haptics: `.medium` shutter, `.success` saved, `.error` crop/save failure, pill haptics as elsewhere. No sounds.
All copy zh-Hans + en (`CheinCopy`). No server call anywhere in the step.

## Tests (CheinUI/Tests/L01FrameTests)
- `OnbStampFrameTests` (earlier): 390-wide layout, ratio clamp + pinch, 4:5 crop rect.
- `OnbStampPhotoTests` (new): crop keeps the photo's top on top; wide photo → centred 4:5 cover crop; the crop follows
  the viewfinder frame on the 390 layout (208 × 260 out of the 362 × 352 card); output width cap; the JPEG has no GPS
  dictionary and keeps its size; the local store saves / replaces / refuses empty / removes; `onb-stamp` is in
  `nativeWhenLive` and still maps to the stamp-camera path for guests and the host.

## Compile
No Swift toolchain in the cloud container, so `swift build` / `swift test` could not run here.
**compile: pending.** I started the `CheinUI compile check` (workflow_dispatch on `native/onb-stamp` at `c921c75e2`,
run 50258480857, job `app`). It was still building after the 20-minute limit (08:37 → 08:58Z). Read the result with
`gh api repos/XXsocietyee/chein-app/actions/runs/50258480857`. If it failed, the errors are in the
"Errors (one per line…)" step. The new code is iOS-only behind `#if os(iOS)` where it uses UIKit/Photos, so a macOS
`swift test` of L01FrameTests should still build.

## For the owner / next lane
- **Owner decision needed:** CLOUD-DATA.md (wave 2/3) still says "`onb-stamp` — do NOT build, list only (owner decision)".
  This branch follows the newer 12-17 brief (`handoff/LANE-ONB-STAMP.md`, option A local-only). Don't merge it if that
  decision still holds.
- Invented (no prototype/mini-program source; please approve or change): the skip pill "先不拍，直接盖印", the Photos
  switch and its copy, the save button "存到这台手机" (the mini-program's "存入集邮册" would be wrong: nothing goes to the
  album here), the local-only footnote, and the photo-library fallback inside the camera-fault card (the mini-program
  comment says album picking is deliberately not offered; the brief asks for take/choose and the simulator has no camera).
- The Photos purpose string (`NSPhotoLibraryAddUsageDescription`) lists walk card / medal card / city stamp slip / club
  game code, not the first-stamp photo. Not edited (it is covered by App Store contract checks); consider adding it.
- The viewfinder card has no live camera preview: the shutter opens the system camera (as L04 city-stamp and L05
  p3-stamp-camera do), and the crop is the viewfinder frame cover-mapped onto the full photo. A live
  `AVCaptureVideoPreviewLayer` in the card would match the mini-program more closely; not done (can't be checked here).
- Pinch applies the damping from the gesture start (`pinched(base, scale)`), not per touch-move compounding as in
  `index.js`; the clamp (0.4–0.9) is the same.
- The local photo is not yet read anywhere (passport/album). `OnbStampStore.standard.load()` is the hook for that, and for
  moving it to the account after sign-in.
- `nativeWhenLive` only applies when live providers are registered (the production `AppSession` always registers them);
  fixture mode without a session keeps the old mapping.
- Not checked on a simulator or device.
