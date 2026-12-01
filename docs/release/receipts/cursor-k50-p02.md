# K50-P02 six mini-program pages

Branch `cursor/1128-k50-p02` from `cursor/1128-mp-page-specs` @ `1099449052d5914b5f1895d64564cdfb49665f03` (includes `ui/combined-r7` `620ee83b0`). Compared only the six sanitized specs under `docs/mp-pages/`. No restyle. Money switches unchanged. `PlayerLaunch.merchantCenterEnabled` stays false in Release. No `String(localized:)`. `App/AppSession.swift` stays 7976 lines (ceiling 7977). `RuntimeDependencyConfiguration.init` order stays devices, sensors, artworkHosts. No deploy, no SQL, no secrets.

## Fixed

| Page | What changed |
|---|---|
| `pages/play/merchant/index` | 「评价安全感受」 only in the 已核销 branch (`node.done`), and only when the row has a merchant id. Direct link and an unopenable store entry show 链接已失效 · 返回. The direct link returns home. The in-app entry returns to the play page. The merchant center stays off. |
| `pages/play/circle/index` | The play-page card loads offers, opens with an invite, records a shop, answers the theme, and saves city keywords from shops already recorded. A shared link is unchanged: a topic redirects to play, a missing topic stays 探索链接不完整 · 返回首页. |
| `pages/play/poi-challenge/index` | A link with no `poiId` shows 挑战暂时打不开 · 返回地图. 返回地图 on a link opens nearby. An in-app push still navigates back. |
| `pages/playkit/index/index` | Placeholder. A link reopens the home tab. No actions and no API. |
| `pages/publishkit/index/index` | Placeholder. A link reopens the home tab. No actions and no API. |

## Already matching

| Page | Why it was left |
|---|---|
| `pages/play/merchant/index` | In-play actions already match the spec: 我已到店 (purpose, then one location fix), 出示核销码, 更多 scan/photo, game and task sheets, consent revoke, perk blocked status, map. API paths stay `api/play/nodes`, `checkin`, `arrive`, `photo`, `answer`, `action-context`, `api/compliance/consents`, `consents/latest`. Writes stay gated. |
| `pages/play/circle/index` | Circle API paths were already on the play grant: offers, session, join, card, record, answer. The deep-link shell already redirects to play or home. |
| `pages/play/poi-challenge/index` | Photo, quiz, and gap states, 导航, 挑战暂时打不开, the city-stamp redirect, and the medal screen were already on `ChallengePOIView`. APIs stay `GET /api/city/nodes/` and `POST /api/city/nodes/{id}/complete`. |
| `pages/activity/detail/index` | An `id` link opens `ActivityDetailView`. Loading and failure use 活动详情. The page has no API of its own. A bare path with no id stays rejected. The in-app screen is the same detail. |

## Lane-layout

Left on screen. These are placement or wording, not a missing action.

| Page | Left as-is |
|---|---|
| `pages/play/merchant/index` | 评价安全感受 stays in the scroll. It is not moved beside the 地址 button in the bottom bar. |
| `pages/play/circle/index` | The card uses the existing type and color tokens. It is not redrawn to match the mini-program pixel for pixel. |
| `pages/play/poi-challenge/index` | The gap line stays 「距离 %lldm」. Photo, quiz, and the navigate button are already on that row. |
| `pages/activity/detail/index` | A loaded hero keeps the activity name and hides 「活动详情」 until the hero scrolls away (verify-r1). |

## Owner-only

- `PlayerLaunch.merchantCenterEnabled` is true only under `DEBUG || TEST`, and false in Release. This round does not turn the merchant center on. `pages/play/merchant/index` is not a merchant-center page.
- Payment, payout, withdrawal, and virtual-goods switches are unchanged.
- No secrets, no SQL, no deploy.

## Gates

`tools/check_scaffold.py` PASS (21842 bilingual keys) after `python3 tools/build_page_route_table.py` (playkit and publishkit entered the generated page table; 268 pages). No new Swift file, so `generate_project.py` was not required. `tools/check_a11y_lint.py` 0 new. `tools/check_appsession_ratchet.py` PASS (7976 < 7977). `python3 -B tools/contract_ratchet.py --check` 46 failing, baseline 46, new 0.
