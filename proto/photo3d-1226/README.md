# photo-3D 玩法模板 · HTML 原型

One photo of a street detail becomes a relief that players turn, scan and align. Plain HTML, CSS and WebGL 1. No library, no CDN, no web fonts, no build step.

## Open it

- Desktop: open `index.html`. The stage is 393×852.
- iPhone: serve this folder and open it in Safari. Tilt and offline use need **https**; over plain http, drag still works. After the first https visit it opens without a network.

## Screens

| Link | Screen | What to do |
|---|---|---|
| `#index` | 索引 | Links to every screen |
| `#capture` | 拍摄 | Pick a sample scene and press the shutter, or import a picture |
| `#relief` | 立体程度 | One slider, flat to deep; drag to orbit (±32° / ±20°) |
| `#pins` | 放置线索 | Tap the relief, 1–3 clues: 提示, 答案, and 不限 / 角度 / 深度 |
| `#save` | 保存 | Summary with the size estimate, then 玩家预览 |
| `#artifact` | 立体地点 | Tilt, drag, pinch; tap a clue to answer it |
| `#peek` | 换个角度看看 | Parallax Peek: drag left about 25° until the tablet behind the column is clear. Answer `1926` |
| `#slice` | 深度扫描 | Depth Slice: move the scrubber to about 62. Answer `7` |
| `#ghost` | 对齐 | Ghost-Match: 移动 and 旋转 the wireframe onto the building, hold half a second |

Desktop: the wheel zooms and the arrow keys orbit.

## How the relief works

`js/relief.js` turns a photo and a grey depth map into a 216×288 grid. No triangle spans a sharp depth step: those cells are split into a near and a far half and trimmed per pixel. The gap that opens when you turn is filled with darkened colour from the far side.

`js/scenes.js` draws both sample scenes and their depth maps on canvas. There are no photo files.

## Real and simulated

Real: the mesh, occlusion, orbit limits, clue placement on the surface, angle and depth limits, the three mechanics, saving in this browser.

Simulated:
- The viewfinder shows a sample scene, not the camera.
- An imported picture gets a stand-in depth map (centre bulge plus blurred brightness), not a measured one. It is lost on reload.
- 换个角度看看 and 对齐 always use 街角立面, and 深度扫描 always uses 旧木门. They do not use the creator's own scene or clues.
- 对齐 has a drawn street behind it. There is no camera and no tracking.
- The size label is fixed text. Nothing is uploaded.
- Safari on iPhone has no vibration, so only the grey tick shows there.

## Check

`node tools/check.js` plays every screen; `node tools/check.js --shots` writes `shots/`. Both need Playwright with Chromium.

## Screenshots

| 立体程度 | 放置线索 | 立体地点 |
|---|---|---|
| ![](shots/1-relief.png) | ![](shots/2-pins.png) | ![](shots/3-artifact.png) |

| 换个角度看看 | 深度扫描 | 对齐 |
|---|---|---|
| ![](shots/4-peek.png) | ![](shots/5-slice.png) | ![](shots/6-ghost.png) |
