# AR lane report: player polish, creator setup, import, Object Capture

Branch `cursor/ar-creator`. There are four commits after `54a4a8a59`, and each one names its "based on" refs:

| Commit | What |
|---|---|
| `b97887a3f` | The previous agent's 扫完回复 sheet, reviewed and kept (kind tiles, 显形 rows, upload consent, review state) |
| `a8684bd23` | Player: 显形 AR on RealityKit |
| `e87e44b5b` | Creator setup, USDZ/GLB/Reality import with on-device conversion, Object Capture, 在 AR 里试放 |
| (this file) | Report |

Compile run (green): https://github.com/XXsocietyee/chein-app/actions/runs/50381938482

## What changed

### Player (RealityKit): `App/PlayKitSpatialRevealView.swift`, `App/PlayKitRealityModel.swift`
- `PlayKitSpatialSurfaceHost` (`App/PlayKitSpatialRevealView.swift:132`) is a full-screen cover:
  - glass × button, title pill, 改成叠图 button
  - a status card while ARKit is limited
  - a success haptic when the model is placed
  - a 15 s fallback to the 2D overlay (off in the creator's try-out)
- `PlayKitARSurface` (`:240`) is a UIViewRepresentable around `ARView`. It runs a manual `ARWorldTrackingConfiguration` with:
  - horizontal planes and `environmentTexturing = .automatic`
  - `.personSegmentationWithDepth`
  - LiDAR `sceneReconstruction = .mesh` with occlusion
  - the image marker with `automaticImageScaleEstimationEnabled`
- `ARCoachingOverlayView` handles coaching. Placement is a raycast on tap (`place(transform:)`, `:357`).
- Once placed, `installGestures` allows move, rotate and pinch. The model gets a `GroundingShadowComponent` (iOS 18+; older versions get a contact disc) and a short spring appear, which Reduce Motion turns off.
- `PlayKitRealityModel` (`App/PlayKitRealityModel.swift:8`) loads `.usdz`/`.reality` natively. `.glb` goes through the bounded `PlayKitGLBPolicy` first, then `GLTFRealityKitLoader`. The policy runs first because GLTFKit2 can `fatalError` on bad input. Models are fitted to a longest side.
- Marker scale (`Core/PlayKitSpatialContracts.swift:26-51`) is decided in this order:
  1. the approved width
  2. otherwise the creator's `markerWidthCm`
  3. otherwise ARKit estimation (`markerScaleEstimated`); before this change, the player refused to start.
- Player approval is now switched on for plane and marker (`App/ReviewedPlayerWriteLeases.swift:945`, `:1797`). The artwork and model hosts come from the API host, and `RuntimeDependencyConfiguration.withSpatial` is at `Core/RuntimeDependencyConfiguration.swift:41`.

### Creator setup: `App/MPGap/AccountPublish/TemplateScanARViews.swift`
- **认一张图**: take a photo (`CityCameraCapture`) or pick one. `TemplateScanMarkerCheck` (`TemplateScanModelImport.swift:197`) runs `ARReferenceImage.validate` plus a 480 px minimum before upload. The real width is entered in cm (`:362`, range 3–300 cm).
- **Model size**: either "fit" or a real size in cm for the longest side (`:374`, range 1–800 cm). It is stored as `scan.modelSizeCm`.
- **在 AR 里试放** (`TemplateScanARTryOut.swift:12`): opens the same RealityKit host with the draft. It uses the local file when one exists, otherwise the uploaded URL.
- Review labels are **待审核 / 已通过 / 未通过**. A "local only" state shows before upload.

### Import + conversion: `App/MPGap/AccountPublish/TemplateScanModelImport.swift`
- Models come in two ways:
  - the Files picker
  - Share sheet → "Open in 城瘾": `Config/Info.plist:24` (`CFBundleDocumentTypes` usdz/reality/glb) and `App/NativeSessionServices.swift:36`, which lands in an inbox banner in the 3D row (`TemplateScanIncomingModel`, `:147`).
- `TemplateScanModelPipeline.prepare` (`:50`) handles each format:
  - **GLB**: bounded policy → GLTFKit2 → SceneKit, centred and grounded → `.usdz` (`convert`, `:96`). The UI shows a "converted" chip.
  - **USDZ**: the zip structure is checked by `USDZArchive` (`Core/TemplateScanModelBudget.swift:45`), and texture sizes are read without decoding.
  - **.reality**: loaded with RealityKit to count faces.
- The budget is in `Core/TemplateScanModelBudget.swift:5`:
  - warn at 100k faces or 2048 px textures
  - block above 300k faces, 4096 px or 50 MB
- AR Quick Look (Object | AR) is at `:171`.
- Local copies live in Application Support/scan-models/<draft>/, excluded from backup.

### Object Capture: `App/MPGap/AccountPublish/TemplateScanObjectCaptureView.swift`
- **LiDAR iPhones** (`TemplateScanObjectCapture.isSupported`, `:11`): the flow (`:16`) is intro → `ObjectCaptureView` guided capture → `PhotogrammetrySession` `.reduced` → USDZ. The result goes through the same import, budget and Quick Look.
- **Other devices**: a "怎么做 3D 模型" tall sheet (`:205`) suggests Scaniverse, Polycam or KIRI exported as USDZ or GLB. It says that AI image-to-3D models are not accepted.

### Tests
- `Tests/CoreTests/TemplateScanARTests.swift`: model size, marker width, oversize, budget verdicts, USDZ parsing.
- `Tests/CoreTests/PlayKitSpatialTests.swift`: scale estimation and creator width.
- `Tests/AppUnitTests/TemplateScanModelPipelineTests.swift`: GLB → USDZ, type and magic gates, inbox.
- Maestro: `e2e/maestro/creator-ar-scan.yaml`. Steps that need a real device only run with `LOCAL_DEVICE=1`.
- `swift test` on the Core package passes 40/40.
- Three Python contract checks fail, and they fail the same way on the baseline: k40, k50 cold start, and the play_experience import.

## What the backend rejects today (read-only `~/chengyin-promo`, TEST only, nothing deployed)

| Where | Rule today | Effect on the app |
|---|---|---|
| `AppUploadService.OSS_EXTENSIONS`, `MimeTypeUtils` (magic) | Only `.glb` is a model | A USDZ or .reality upload would be rejected |
| `AppMediaAssetService` / `AppMediaReferenceGuard` regexes | Only `glb` maps to MODEL3D | — |
| `AdvancedGameConfigValidator` | "3D 模型只支持 .glb" | — |
| `AdvancedGameRuntimeServiceImpl` ~3234–3242 | Passes only `overlayUrl`, `arMode`, `markerUrl`, `modelUrl` | `markerWidthCm` / `modelSizeCm` are saved but never reach players |

Because of this, `TemplateScanAR.serverModelExtensions = ["glb"]` (`Core/TemplateScanAR.swift:21`) controls what the app sends today:
- **GLB imports**: the original GLB is uploaded, and the converted USDZ is kept only for local preview.
- **USDZ, .reality and Object Capture results**: they stay on the device. The creator can still try them in AR, and the row explains that upload is pending.
- **Players**: marker scale falls back to ARKit estimation, and model size falls back to the default fit.

**Smallest backend change (proposed, not made):**
1. Accept `usdz` and `reality` in `OSS_EXTENSIONS`, `MimeTypeUtils` (zip magic `PK\x03\x04`; `model/vnd.usdz+zip` or `application/octet-stream`) and both MODEL3D regexes. Keep manual review and the 50 MB `FileUploadUtils.DEFAULT_MAX_SIZE`.
2. In `AdvancedGameConfigValidator`, allow `.usdz`/`.reality` model URLs and validate the optional `markerWidthCm` (3–300) and `modelSizeCm` (1–800).
3. In `AdvancedGameRuntimeServiceImpl`, pass `markerWidthCm` and `modelSizeCm` through with `putNumber`, next to `modelUrl`.

After that, add `"usdz", "reality"` to `serverModelExtensions`. That is the only app change needed.

## Open questions for the owner
1. **USDZ on the backend**: ship the three-part change above? Until then only GLB reaches players.
2. **AI image-to-3D**: excluded in v1 (AIGC filing). The how-to sheet says so. Nothing in the app generates models.
3. **Player approval is now on** for plane and marker, with hosts taken from the API host. Is that acceptable, or should it be limited to an allow-list from the server?
4. **Marker scale estimation**: when no width is set, ARKit estimates the scale instead of refusing to start. Keep that, or require a width when publishing?
5. **One commit for steps 2–4**: the model row opens both the scanner and the how-to sheet, so separate commits would not compile on their own.

## Compile
**Green:** https://github.com/XXsocietyee/chein-app/actions/runs/50381938482 (iOS Simulator build, no signing; commit `ar-player: card material opacity…`).

History:
- Run 50374434998 failed once on `.transparent(opacity: 1)`, which needs a float literal. That is fixed.
- Run 50371568022 never got a macOS runner (capacity).

## Next steps (iOS 27, outside v1; refs in AR-REFERENCES.md)
- **Object tracking (WWDC26 283)**: anchor a reveal to a real statue or sign through a Create ML reference object. This is the biggest upgrade for MARKER mode, and it needs a new `arMode` value plus a reference-object upload on the backend.
- **RealityKit advances (WWDC26 279)**: thermal-state handling and LOD in the player (cheap once iOS 27 is the build SDK), soft shadows in place of `GroundingShadowComponent`, and Gaussian splats (with MetalSplatter as the iOS 26 fallback) for scanned places.
- **Background Assets (WWDC25 325)**: per-city model packs instead of downloading each model separately.
