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
