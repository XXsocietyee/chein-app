# Play pages of batch 27, small repairs (for batch 28)

Branch `ui/pictures-27d-1224`, base and PR target `ui/batch-1222-b28` (newest head). **Finish by 15:00 UTC.** The common rules at the top of `WAVE-B-1224.md` (same branch as this file) apply word for word. Lane L20Play and one sample in L05Journey. No kit change, no `App/` file, nothing in `play-story` / `play-chapter` (`FidDReplay.swift`, `FidDMedia.swift`: other owner). `ui/lane-back-1224` (#1102, batch 29) changes `L20Play/Catalog.swift` and `Chrome.swift`: keep your changes there as small as possible.

All sizes are read from pictures with 1 px = 1 pt. Find the cause first, then repair it at the root, not per page.

1. **`play-scan`: a hard edge under the bar.** The dark layer over the camera picture starts below the navigation bar (about 128 pt from the top), so the strip behind the status bar and the back button is clearly lighter. In the HTML the layer covers the whole screen evenly. Same check for `play-scan`'s other states and for every L20 page with a full picture or camera under a clear bar.
2. **`poi-challenge` (and `@live`): 提交 cannot be read while it is off.** Grey text on a grey button. The HTML, and every other page of ours, has dark text on the dimmed white button. Use the kit's disabled primary button as on `login`; the cause may be an opacity without `.compositingGroup()` (see #1097, point 8). Check the other L20 buttons that wait for something (`GateButton`, `PButton(enabled:)`).
3. **Page edge.** The large title of `play-hub` stands at 20 pt, the cards at 16 pt; the two bottom buttons of `play-recap` stand at 20 pt, the cards at 16. HTML: one edge for all. Use `CheinSpace.side` for both. Check the other L20 pages with a large title or a docked pair of buttons (`play-lead`, `play-merchant`, `play-arrive`, `station-reveal`).
4. **`play-lead`: the map starts about 15 pt under the bar** with a visible hard edge above it. In the HTML the map touches the bar. Same on `play-arrive`, if it has the gap in your reading.
5. **`journey-report@live` (sample data only).** The picture has no route line and no stop photo, so the page looks emptier than it is. Give the live sample (`L05Journey`, the Debug-only live sample of the report) a run with at least three stops with coordinates and one stop with a photo from `CheinAssets`. Nothing of this may reach a Release build (`check_release_sample_data`).
6. Tests: for each point the smallest one that fails before and passes after.

PR line: `Pictures: play-scan poi-challenge poi-challenge@live play-hub play-recap play-lead play-arrive play-merchant journey-report@live`
