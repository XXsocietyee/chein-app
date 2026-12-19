# Seasonal stamp badges (owner feedback 12-19)

Every `*.webp` here is rendered by `build-badges.js` with the owner's mini-program badge renderer, copied unchanged
into `src/`:

| File | From | Commit |
|---|---|---|
| `src/enamel-pin.js` | `XXsocietyee/chengyin` · `chengyinhub-xcx/subpackageP3/pages/badge-wall/index/enamel-pin.js` (勋章墙 珐琅徽章, owner 2026-10-28) | `c058481b` |
| `src/glyphs.js` | same folder, `glyphs.js` (only its `draw` hook is used; the stamps add their own glyph) | `c058481b` |
| `src/noto-serif-sc-900-subset.woff2` | Noto Serif SC Black, subset to the 19 stamp characters (fonts.google.com), SIL Open Font License 1.1 | — |

The renderer is the one the badge wall uses for 开始在场 / 完成一程 (`assets/xcx/badge-arrival.png`, `badge-route.png`):
shaped plate, raised metal line on every colour edge, thick rim, domed hard-enamel gloss; locked = line art only.

| Files | What |
|---|---|
| `stamp-N.webp` | 冬季·老城 stamp N (order of `P.bp.set.stamps`), free base version — silver |
| `stamp-N-m.webp` | merchant colour version — gold, in the merchant's two colours (only stops that have one) |
| `stamp-N-l.webp` | not stamped yet — line-art silhouette |
| `hidden.webp` / `hidden-l.webp` | hidden variant 夜雪·九曲桥 found (幻彩) / not found (“?” line art) |
| `set-<id>.webp` / `set-<id>-l.webp` | cover pin per stamp book (passport-sets), started / not started |
| `reward-white.webp` / `reward-gold.webp` | the numbered completion pin, white card / gold card |

No personal data. Rebuild: `node proto/assets/badges/build-badges.js` (Playwright + Chromium).
