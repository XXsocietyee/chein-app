# 城瘾 (Chein) — app implementation handoff

Everything needed to build the native iOS app from the approved HTML prototype. Start with `docs/02-HTML-to-SwiftUI-Handoff.md`.

## What's here

| Path | What it is |
| --- | --- |
| `docs/01-Design-Standards.md` | The design system: principles, colour, materials, type, spacing, capsule geometry, motion, haptics, navigation, components, language, accessibility |
| `docs/02-HTML-to-SwiftUI-Handoff.md` | The implementation process: freeze the spec → design system → screens → 1:1 verification; clean-code rules; pitfalls |
| `docs/03-Owner-Decisions.md` | The product owner's binding decisions (numbered; later items override earlier ones). Read before changing any behaviour. |
| `docs/04-Design-Research-Notes.md` | Research behind the standards (Apple HIG, other systems), with the gap list |
| `docs/05-Feature-Gaps.md` | Feature comparison with the WeChat mini-program |
| `design-system/tokens.json` | Machine-readable tokens: colours, type, spacing, radii, glass, springs, haptics, capsule geometry |
| `design-system/proto.css`, `proto.js` | Reference implementation of the tokens, components, navigation, springs, gestures in the prototype |
| `motion-study/` | Frame-by-frame measurements of the reference recordings (Telegram, Trip Way, Apple Music) — `SPEC.md` |
| `audits/` | Apple Design Award audits, rounds 1–4 (latest first: `AUDIT-4.md`) |
| `prototype-html/` | The runnable prototype. Open `index.html` in Safari or Chrome (keep the folder together; games load from `games/`). |
| `prototype-source/` | Prototype source: `pages/**` (one module per area, pages registered with `Proto.page({ id, states, … })`), `data.js` fixtures, `i18n.js` English, `games/` |

## Viewing the prototype
- Open `prototype-html/index.html`. The right panel lists every page and state; the phone is interactive.
- `index.html?lang=en` for English. `index.html?phone` for the phone only.
- Jump to a page: `index.html#/<page-id>` (ids in `prototype-source/manifest.js`).
- Live online copy: https://claude.ai/code/artifact/285a7fdb-744b-4dbb-bfbd-3e568e93bf8e
- Git: repo `chein-app`, branch `proto/player-html` (prototype under `proto/`).

## Rules that must not be broken
- Brand: 城瘾 (Chinese) / Chein (English). Never 城印.
- No UI sounds; haptics only.
- Settings pages are solid black; content pages use blurred content backgrounds.
- White primary buttons; no blue text buttons; one glass ✕ for every pop-up.
- The three finished games (City Monopoly, Mist, City Orienteering world) are reused, not rebuilt.
