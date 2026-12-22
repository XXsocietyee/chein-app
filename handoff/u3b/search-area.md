# Search this area (a state of search-map)
Drawing: `search-area.html`. The map page belongs to the mini-program: **change nothing else on it** (search field, filter, layer switch 全部 / 活动 / 店铺, result
button, colours of the page stay).
- The button 搜这一片 (white, 42 pt, top centre under the search field) appears 0.3 s after the map stops, if its centre moved more than half a screen or the zoom
  changed by more than one step since the last search. It never shows during a drag, on first open, or while results load for the first time.
- Tap: the icon turns while loading, the old pins stay; then old pins shrink away and new ones pop in one after another (40 ms apart, at most 12), the
  result button changes its number, the button goes. Nothing found: 这一片还没有 in the result button for 2 s, pins cleared, button stays.
- The search text and filters stay. Moving back does not search by itself. 回到我的位置 also counts as moving.
- Server is live: the same search as before with the visible area's centre and radius. See `App/SearchMapExplorerView.swift` (`startLoad`, viewport handling) for
  the limits: largest radius, city limits, paging, and the message when the server says too often.
- Prototype: file `zzzzzz-u3/search-area.js` that wraps the existing `search-map` page; new states `moved`, `searching-area`, `area-empty`. Native: `U3SearchArea*.swift` in the module
  that owns the map page: the button, a small model (when to show, last searched area) with unit tests, and the one-line hook.
**Accessibility:** VoiceOver announces 可以搜这一片 once; reachable without dragging. Reduce Motion: pins swap with a fade. **Haptic:** light on tap.
