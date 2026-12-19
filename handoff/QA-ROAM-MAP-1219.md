# QA-ROAM-MAP-1219 — QA-035: roam session shows the real map

Branch `qa/roam-map-1219` (from `origin/qa/round2-1219`). Issue QA-035: 开始漫游 / `roam-session` drew the
`L03Map` art canvas (unit coordinates) instead of the real MapKit map the 漫游 tab uses. The approved HTML
prototype already shows a real map in the roam session, so no new page / no HTML review.

## What changed

| Step | Commit | Files | Evidence |
|---|---|---|---|
| 1. Map seam in CheinUI | `CheinUI L03: roam-session map seam …` | `CheinUI/Sources/L03RoamLive/L03RoamWalkData.swift`, `RoamWalkLiveView.swift` | COMPILED |
| 2. App MapKit surface + registration | `App L03: real MapKit roam-session map …` | `App/CheinDataL03RoamWalkLive.swift`, `App/CheinDataL03RoamLiveLive.swift` | COMPILED |
| 3. This report | `handoff: QA-ROAM-MAP-1219` | `handoff/QA-ROAM-MAP-1219.md` | — |

- **Seam (CheinUI, no MapKit):** `L03WalkMapScene` (track, fix, places — the walk's own GCJ-02 coordinates) and
  `@MainActor protocol L03RoamMapSurface { func walkMap(_:onPlace:) -> AnyView }`, resolved through
  `CheinData` as `L03WalkWire.map`.
- **Live walk page (`L03WalkLivePage`):** when a surface is registered the map layer is the surface's view;
  otherwise (previews, CheinHost, tests) it keeps `L03Map` + the projected track canvas. HUD, mist ring, top row,
  banners, phase panel/dock and the 附近据点 sheet are unchanged. Tapping a pin opens the existing 附近据点 sheet.
- **Guest/sample `RoamSessionPage`** still draws `L03Map` (sample fallback), untouched.
- **App surface:** `L03RoamWalkLive` (same recorder instance as the walk data) conforms to `L03RoamMapSurface` and
  is registered in `L03RoamLiveLiveRegistration`. The view is MapKit with the 漫游 tab's (`CityMapLayer`) style:
  `.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll)`, dark colour scheme,
  `MapCompass` only, `UserAnnotation`, route `MapPolyline` (accent, 4 pt), place pins (checked = success,
  shop = warning, place = primary; 44 pt hit), and this walk's fog via `RoamLiveFogProjection` → `FogMapOverlay`
  (same as the old walk screen's `RoamLiveFogHost`, without its coverage badge so the HUD stays as is).
  Camera: follows the user location, falls back to fitting the content.
- **GCJ-02:** track/places/fog cells are the recorder's GCJ-02 values drawn unchanged, exactly as CityKit and the
  old `RoamLiveSessionView` do (MapKit in China renders GCJ-02; the user dot is MapKit's own).
- **Copy:** no new user-facing strings (pin titles are place names, hidden).
- No `project.pbxproj` change (no new App file).

## How to verify on the simulator

1. Build Debug, sign in on the TEST backend, allow location (While Using).
2. Set a China location, e.g. Shanghai Jing'an:
   `xcrun simctl location booted set 31.2235,121.4456` (or the XcodeBuildMCP `set_sim_location` tool with
   latitude 31.2235 / longitude 121.4456).
3. 漫游 tab → 开始漫游 → 同意并开始. Expect: dark flat MapKit map (same look as the 漫游 tab), blue user dot at the
   set location, HUD (时间 / 公里 / 点亮地块), mist ring, dock and buttons exactly as before.
4. Walk: `xcrun simctl location booted start --speed=1.5 31.2235,121.4456 31.2250,121.4480 31.2268,121.4501`
   (or several `set_sim_location` calls a few seconds apart). Expect the accent route line to follow the dot and
   the fog to clear over the walked geohash-7 cells; 点亮地块 increases.
5. Places nearby appear as dots; tapping one opens the 附近据点 sheet. Checked-in places turn green.
6. Sample fallback: signed out / CheinHost preview of `roam-session` still shows the `L03Map` art canvas.

## Compile

Green: https://github.com/XXsocietyee/chein-app/actions/runs/50471691113 (Questify scheme, BUILD SUCCEEDED, at commit of step 2).

## Left / notes

- Not run on a device or simulator in this lane (no local xcodebuild per brief); compile only.
- No layer toggles exist on the live walk page, so fog/route are always on there (unchanged scope).
