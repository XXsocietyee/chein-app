# Proto · AR for the 显形 station + 3D model import — report (12-18)

Branch `proto/ar-3d-import` (from `origin/proto/popups-tall`), worktree `~/chein-cur-ar`. HTML prototype only: no Swift,
no xcodebuild, no simulator. Changed only `proto/`; `proto/dist`, `games/` and `inventory.json` are untouched.

## What changed

| File | Change |
| --- | --- |
| `proto/pages/topic-template/ar-3d.js` | New. Pages `station-reveal` (creator) and `ar-reveal` (player), sheets `ar3-mode`, `ar3-howto`, `ar3-fromapp`, `ar3-share`, `ar3-privacy` |
| `proto/pages/core/00-review-status.js` | Both pages registered `{kind:'new', status:'pending', date:'12-18'}` |
| `proto/manifest.js` | Regenerated with `python3 build_manifest.py` |
| `proto/i18n.js` | 98 new English strings appended (existing keys not overwritten) |

Checks: `node vm.Script` syntax check on every edited file; headless Chrome at 430 pt in zh and `?lang=en` on every
state and sheet, with no untranslated text left in English mode and no console errors.

## Review URLs

Serve `proto/` (e.g. `cd proto && python3 -m http.server 8846 --bind 127.0.0.1`), then open the URLs below. Add `&lang=en` after `?phone` for English. Use a new `v=` value on each load so you don't get a cached page.

### 1. Publish → station → 显形 settings (`station-reveal`)

Base: `http://127.0.0.1:8846/index.html?phone&v=1#/station-reveal?state=STATE`

| State | What it shows |
| --- | --- |
| `normal` | AR mode 放在地上, no model yet: 从「文件」导入 / 从扫描 App 导入 / 怎么做 3D 模型 |
| `off` | 不开: 3D 模型 block hidden (the mini-program only shows the model row when AR is on) |
| `marker` | 认一张图: adds the 识别图 tile |
| `privacy` | First upload: privacy gate (C) before the file picker |
| `uploading` → `review` | Upload progress, then auto-advances to the preview card (待审核) |
| `converting` → `usdz` | USDZ picked: "converting to GLB" progress, then the card with the chip 已从 USDZ 转成 GLB |
| `heavy` | 18.2 万面 / 4096 texture: warning banner with the budget advice |
| `too-big` | 10MB pre-reject with the mini-program oversize message |
| `approved` | 认一张图 + model 已通过 |
| `rejected` | 未通过 with reason (AI-generated from an image), 重新提审 |
| `shared` | Arrived from a scanning app's share sheet: pick which AR station gets the model (C) |

On the model card you can drag to rotate, or tap 转动模型. 替换 opens an action sheet (B). The trash button opens a confirm dialog (A): 删除 3D 模型？

### 2. 导入 3D 模型 tall sheet (type D)

Open `#/station-reveal?state=normal`, then tap 怎么做 3D 模型. You can also reach it from 替换 → 怎么做 3D 模型.

The sheet covers:
- scanning with the iPhone camera (Object Capture needs a LiDAR iPhone, iPhone 12 Pro or a later Pro model);
- scanning apps: Scaniverse, Polycam and KIRI Engine;
- file requirements: GLB or USDZ, 10MB maximum, at most 10 万 faces, textures at most 2048;
- 暂不接受: AI image-to-3D models, because of the generative-AI filing;
- review.

The bottom dock shows a legal line, a primary button 从「文件」导入 and a secondary button 从扫描 App 导入.

### 3. Player AR reveal (`ar-reveal`, full screen, no tab bar)

Base: `http://127.0.0.1:8846/index.html?phone&v=1#/ar-reveal?state=STATE`

| State | What it shows (pill wording from `ar-gate.js` `pillOf`) |
| --- | --- |
| `normal` | Aim frame + 对准这一站的码; tap → `plane-find` |
| `plane-find` | Hunting reticle + 对着地面慢慢移动手机 + 看不到？改成叠图; auto → `plane-found` |
| `plane-found` | Solid reticle + 点一下屏幕，把它放在这儿; tap → `plane-placed` |
| `plane-placed` | Model on the floor + reply bubble |
| `marker-find` | Marker thumbnail in the pill + 对准这张图; auto → `marker-tracked` |
| `marker-tracked` | Model standing on the image + reply bubble |
| `fallback` | Overlay image on the camera (the `ar-gate` fallback) + reply bubble |

## Mini-program grounding (read-only, `~/chengyin-promo/chengyinhub-xcx`)

- `pages/publish/temp/index.js` and `.wxml`:
  - `advanced.scan.arMode` values NONE / PLANE / MARKER, with the labels and subs 不开 / 放在地上 / 认一张图;
  - 识别图 only for MARKER;
  - the model row appears only when AR is on;
  - `uploadScanModel` takes `.glb` through `chooseDocument` (`wx.chooseMessageFile`), with a 10MB pre-reject and the shared oversize message;
  - with no model, the 显形图 becomes a 立牌.
- `pages/playkit/components/playkit-scan/ar-gate.js`:
  - AR runs only when all five conditions hold, otherwise it falls back to the overlay;
  - pill text and 看不到？改成叠图 / 退出 are copied as-is.
- `pages/privacy/components/media-model-preview`: the review labels 待审核 / 已通过 / 未通过 / 审核暂不可用, and the buttons 本人预览 / 转动模型 / 重新提审.
- `components/cy/privacy-gate`: 隐私保护 / 同意并继续 / 暂不同意.

## Pop-up rules A–F

| Pop-up | Type |
| --- | --- |
| Remove the model | A dialog (destructive, two buttons) |
| 替换 | B action sheet |
| AR mode picker, privacy gate, 从扫描 App 导入 steps, share receipt | C medium sheets |
| 导入 3D 模型 how-to | D tall sheet with a large title and a pinned dock |
| Player AR | Full-screen page |

C sheets get the house ✓ in the header, wired to their primary button, the same as every other C sheet.

## Open questions for the owner

1. **USDZ: convert server-side or in the app?**
   - The mini-program only accepts `.glb`, so the backend and the mini-program player expect GLB.
   - Server-side conversion (USDZ → GLB on upload) means one pipeline for both clients, but adds a conversion service and a converting state. The prototype shows the converting state.
   - In-app conversion (ModelIO / RealityKit export on iOS) costs no server work, but GLB export from USDZ isn't built into iOS and needs a library.
   - The alternative is to store both formats: USDZ for iOS Quick Look / RealityKit, GLB for the mini-program.
2. **On-device Object Capture needs LiDAR.** Do we build an in-app scanner (LiDAR Pro iPhones only), or keep v1 to importing from the Camera, Files and scanning apps only (current prototype)? A non-LiDAR user can still use Polycam or KIRI in photo mode.
3. **Poly and texture budget.** These are proposals and need checking against the mini-program renderer (`xr-frame`) on a low-end Android:
   - the 10MB maximum (from the mini-program);
   - a warning above 10 万 faces;
   - a warning above 2048×2048 textures.
   Should we warn, or block? Should we auto-decimate on the server?
4. **Review label.** The brief said 审核中, but the mini-program uses **待审核** (HOLD). The prototype follows the mini-program; tell me if it should be 审核中.
5. **AIGC wording.** 暂不接受 "AI 从图片生成" cites the generative-AI filing (备案). Is it fine to say this to creators, or should it be a neutral "第一版只收实物扫描的模型"? How would review detect AI models (manual review only)?
6. **No-camera state.** The mini-program falls back to "用微信扫一扫", which the app doesn't have. The prototype omits this state. What should the app offer: Settings plus a manual code entry?
7. **Share-sheet target.** When a model arrives from another app, which stations are listed? The prototype lists only AR-enabled 显形 stations in the current topic. What should happen if the creator has no draft open?
8. **Rights.** The how-to and dock carry "上传即表示你有权使用这个模型", plus a note about trademarks and portraits. Does legal want stronger wording?
