# Cursor lane: native creator-side AR (显形 station) — owner 12-18: "native creators should set up AR now"

Worktree `~/chein-cur-ar2`, branch `cursor/ar-creator` (from `origin/native/launch-1217`, target build 25). Push after
every commit. Never use `/Volumes/iOS_Dev_Drive`. **No local xcodebuild / simulators.** Compile check:
`gh workflow run cheinui-compile.yml --ref cursor/ar-creator`, then `gh run view --log-failed`; fix until green.
Mini-program is the design: a parity port, copy its words and rules exactly. Never touch production; TEST backend only:
https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech

## Source of truth (read-only `~/chengyin-promo/chengyinhub-xcx`)
- `pages/publish/temp/index.{js,wxml}`: scan section — scan kinds incl. 显形; overlay image (`overlayUrl`) upload;
  `advanced.scan.arMode` NONE / PLANE / MARKER = 不开 镜头上叠一张图 / 放在地上 识别地面或桌面，点一下放在那儿 /
  认一张图 认出你拍的实物照片，贴着它长出来; `uploadScanModel` (.glb via chooseDocument → unified upload channel with
  privacy gate + 10MB pre-reject → OSS url in `advanced.scan.modelUrl`); `clearScanModel`; any MARKER reference photo.
- `pages/publish/utils/publish/advanced-game-config.js`: normalize/validation for `scan.*` (AR off voids modelUrl,
  required fields, error strings).
- `pages/playkit/components/playkit-scan/ar-gate.js` (when the player gets AR vs overlay fallback).
- `tests/unit/*` mentioning arMode / modelUrl / 显形.

## Native target
- `App/MPGap/AccountPublish/AccountPublishGapRound4Views.swift` scan section (today only TEXT reply) + the
  TemplateAuthoring draft model (`draft.advanced`).
- Add: scan kind picker incl. 显形; overlay image picker (reuse the existing creator image upload/review path used by
  cover / photoCheck); AR mode picker; `3D 模型` row: import .glb from Files (UTType `model/gltf-binary` + `.glb`),
  reject > 10 MB before upload, upload through the same media upload service other creator media use (same
  privacy/review gate), show file name + size + review state, rotate preview with the existing GLTFKit2/SceneKit loader
  (`PlayKitGLBAssets`, `OwnMediaModelPreview*`), remove.
- Write the same JSON keys the mini-program writes, so the existing player AR (`PlayKitSpatialRevealView`, entered from
  `App/NativeR2/Games/CameraKits.swift` when arMode is PLANE/MARKER) plays it.
- zh + en strings in the xcstrings. Pop-ups follow the A–F rule (`git show origin/proto/popups-tall:handoff/LANE-POPUPS-TALL.md`).
- Tests: unit tests mirroring the mini-program normalize rules; Maestro flow `e2e/maestro/creator-ar-scan.yaml`
  (pick 显形 + PLANE, 3D row shows; the file-import step tagged `local-only`).
- Check the TEST backend accepts a .glb upload and saves the scan fields (curl with a test account only if no SMS is
  needed; otherwise read the backend code in repo chengyin read-only and report).

## Report
`handoff/CURSOR-AR-CREATOR-REPORT.md`: what changed (file:line), screenshots not required, compile run link, anything
the backend rejects, open questions (USDZ support → v1.1 server-side conversion; AI-generated 3D not accepted in v1).

## UPDATE (owner 12-18, overrides the parity rule above): app-first AR, polished
> "AR doesn't need to be consistent with the mini-program. If the app can do things more completely or better, then
> it's fine. I don't plan to include AR in the mini-program; the app needs to be sufficiently polished and optimized."

Keep the mini-program's JSON keys where they exist (`scan.arMode`, `scan.modelUrl`, `overlayUrl`) so old templates still
play, but design the native experience Apple-first. Study before coding (Apple docs + sample code + WWDC):
RealityKit (`RealityView`/`ARView`, `AnchorEntity(.plane)`, `ModelEntity`, gestures `installGestures` /
`ManipulationComponent`), ARKit (`ARWorldTrackingConfiguration`: planeDetection, `environmentTexturing = .automatic`,
`frameSemantics .personSegmentationWithDepth` people occlusion, `sceneReconstruction = .mesh` + scene-understanding
occlusion/physics on LiDAR, runtime `ARReferenceImage` from the creator's photo for MARKER, `ARCoachingOverlayView`),
Object Capture for iOS (`ObjectCaptureSession` + `ObjectCaptureView`, `PhotogrammetrySession`; WWDC23 "Meet Object
Capture for iOS", sample "Scanning objects using Object Capture"; LiDAR iPhones only — feature-detect
`ObjectCaptureSession.isSupported`), AR Quick Look (`QLPreviewController` / `ARQuickLookPreviewItem`) for USDZ preview.
ARGeoTracking is not available in mainland China — do not use it.

Scope, in order (commit per step, compile-green each time):
1. **Player AR polish** (`PlayKitSpatialRevealView`): move to RealityKit if it improves quality (shadows/grounding,
   environment lighting, people occlusion, LiDAR occlusion), coaching overlay instead of custom pills, tap-to-place +
   pinch/rotate/drag, appear animation (spring scale-in), haptic on place, Reduce Motion respected, graceful fallback to
   the 2D overlay when AR is unsupported/denied/fails, camera-permission copy. Keep frame rate ≥ 60 on iPhone 12+.
2. **Creator setup** (publish editor 显形 station): AR mode (不开 / 放在地上 / 认一张图), MARKER = take or pick the
   reference photo (validate it's trackable: size/contrast; ask for physical width in cm), 3D model row, scale (real-size
   in cm or fit), "在 AR 里试放" live test button that opens the player AR with the draft model.
3. **3D model import**: Files + share-sheet "Open in 城瘾" for `.usdz`, `.glb`, `.reality`; convert GLB → USDZ on device
   (GLTFKit2 → SCNScene → write .usdz, or a better path you find) so RealityKit loads one format; validate (≤ 50 MB
   upload cap unless the backend says less; triangle/texture budget with a clear warning; auto-center + ground the pivot);
   AR Quick Look preview; upload through the creator media upload/review service; review state; remove.
4. **In-app scanning** on LiDAR devices: `ObjectCaptureView` guided capture → on-device `PhotogrammetrySession`
   (reduced detail) → preview → use as the station model. Non-LiDAR: show the import how-to (Scaniverse / Polycam /
   KIRI export USDZ or GLB). AI image-to-3D generated models are not accepted (China AIGC filing).
5. Tall sheets / pop-ups per the A–F rule. zh + en strings. Unit tests for validation/convert; Maestro flow for the
   creator settings (camera/AR steps tagged `local-only`).
Check what the TEST backend accepts (file types/size for model upload; does it store usdz?) — read repo chengyin
read-only and report; propose the smallest backend change if USDZ is rejected (do not deploy).
