## Blank / broken-render gate

282 page×state shots across 30 pages: **279 ok, 3 failing** on 3 pages (BLANK 2, SAME 1).

### Failing

| page | state | verdict | detail |
|---|---|---|---|
| `city-picker` | `locating` | ❌ SAME as normal | std 33.2, Δnormal 0.00 |
| `club-settlement` | `admin` | ❌ BLANK | std 0.0, Δnormal 44.63 |
| `roam-record` | `normal` | ❌ BLANK | std 0.0 |

<details><summary>All shots</summary>

| page | state | verdict | detail |
|---|---|---|---|
| `city-picker` | `normal` | ✅ ok | std 33.2 |
| `city-picker` | `error` | ✅ ok | std 33.7, Δnormal 0.64 |
| `city-picker` | `locating` | ❌ SAME as normal | std 33.2, Δnormal 0.00 |
| `city-picker` | `no-permission` | ✅ ok | std 32.8, Δnormal 0.66 |
| `club-detail` | `normal` | ✅ ok | std 39.5 |
| `club-detail` | `admin` | ✅ ok | std 38.5, Δnormal 6.30 |
| `club-detail` | `admin-activities` | ✅ ok | std 37.7, Δnormal 5.82 |
| `club-detail` | `admin-checkin` | ✅ ok | std 37.8, Δnormal 5.89 |
| `club-detail` | `admin-code` | ✅ ok | std 37.8, Δnormal 5.89 |
| `club-detail` | `admin-events` | ✅ ok | std 37.7, Δnormal 5.60 |
| `club-detail` | `admin-removed` | ✅ ok | std 38.9, Δnormal 11.11 |
| `club-detail` | `admin-roles` | ✅ ok | std 37.7, Δnormal 5.59 |
| `club-detail` | `admin-scan` | ✅ ok | std 37.7, Δnormal 5.81 |
| `club-detail` | `dissolved` | ✅ ok | std 25.3, Δnormal 25.15 |
| `club-detail` | `error` | ✅ ok | std 24.0, Δnormal 25.61 |
| `club-detail` | `events-empty` | ✅ ok | std 40.6, Δnormal 12.94 |
| `club-detail` | `gone` | ✅ ok | std 31.7, Δnormal 27.65 |
| `club-detail` | `guest` | ✅ ok | std 42.8, Δnormal 7.92 |
| `club-detail` | `guest-review` | ✅ ok | std 48.4, Δnormal 17.75 |
| `club-detail` | `loading` | ✅ ok | std 4.5, Δnormal 20.19 |
| `club-detail` | `manage-empty` | ✅ ok | std 41.2, Δnormal 14.12 |
| `club-detail` | `manage-error` | ✅ ok | std 40.6, Δnormal 6.38 |
| `club-detail` | `manage-loading` | ✅ ok | std 39.2, Δnormal 5.01 |
| `club-detail` | `manage-offline` | ✅ ok | std 39.2, Δnormal 5.80 |
| `club-detail` | `member-nopost` | ✅ ok | std 40.1, Δnormal 3.43 |
| `club-detail` | `offline` | ✅ ok | std 41.7, Δnormal 0.53 |
| `club-detail` | `owner` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-accepted` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-contract` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-coop` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-error` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-execution` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-loading` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-pending` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-price` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-publish` | ✅ ok | std 41.7, Δnormal 14.50 |
| `club-detail` | `owner-recruit` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-review` | ✅ ok | std 38.8, Δnormal 5.31 |
| `club-detail` | `owner-run` | ✅ ok | std 38.8, Δnormal 5.32 |
| `club-detail` | `owner-sale-review` | ✅ ok | std 38.8, Δnormal 5.31 |
| `club-detail` | `pending` | ✅ ok | std 44.9, Δnormal 12.61 |
| `club-detail` | `posts-empty` | ✅ ok | std 38.8, Δnormal 3.48 |
| `club-detail` | `posts-error` | ✅ ok | std 38.6, Δnormal 3.42 |
| `club-detail` | `rejected` | ✅ ok | std 48.4, Δnormal 24.33 |
| `club-detail` | `signed-out` | ✅ ok | std 24.7, Δnormal 26.29 |
| `club-event` | `normal` | ✅ ok | std 71.0 |
| `club-event` | `cancelled` | ✅ ok | std 70.5, Δnormal 2.83 |
| `club-event` | `ended` | ✅ ok | std 70.4, Δnormal 3.08 |
| `club-event` | `error` | ✅ ok | std 27.5, Δnormal 42.70 |
| `club-event` | `full` | ✅ ok | std 70.7, Δnormal 2.91 |
| `club-event` | `going` | ✅ ok | std 70.7, Δnormal 2.66 |
| `club-event` | `paid` | ✅ ok | std 70.8, Δnormal 2.45 |
| `club-settlement` | `normal` | ✅ ok | std 63.5 |
| `club-settlement` | `admin` | ❌ BLANK | std 0.0, Δnormal 44.63 |
| `club-settlement` | `clubs` | ✅ ok | std 22.4, Δnormal 28.49 |
| `club-settlement` | `empty` | ✅ ok | std 33.9, Δnormal 32.77 |
| `club-settlement` | `error` | ✅ ok | std 32.6, Δnormal 26.11 |
| `club-settlement` | `export-failed` | ✅ ok | std 63.6, Δnormal 0.50 |
| `club-settlement` | `loading` | ✅ ok | std 19.1, Δnormal 26.52 |
| `club-settlement` | `missing-param` | ✅ ok | std 21.9, Δnormal 26.79 |
| `club-settlement` | `offline` | ✅ ok | std 33.4, Δnormal 27.65 |
| `club-settlement` | `signed-out` | ✅ ok | std 29.0, Δnormal 25.87 |
| `club-settlement` | `zero-balance` | ✅ ok | std 42.5, Δnormal 20.78 |
| `club-transfer` | `normal` | ✅ ok | std 27.0 |
| `club-transfer` | `confirm` | ✅ ok | std 20.3, Δnormal 12.92 |
| `club-transfer` | `done` | ✅ ok | std 27.8, Δnormal 9.36 |
| `club-transfer` | `empty` | ✅ ok | std 32.3, Δnormal 10.47 |
| `club-transfer` | `error` | ✅ ok | std 31.9, Δnormal 10.38 |
| `club-transfer` | `failed` | ✅ ok | std 28.0, Δnormal 8.76 |
| `club-transfer` | `loading` | ✅ ok | std 16.9, Δnormal 6.78 |
| `club-transfer` | `no-permission` | ✅ ok | std 32.7, Δnormal 10.51 |
| `club-transfer` | `pending` | ✅ ok | std 21.7, Δnormal 8.05 |
| `dc-calendar` | `normal` | ✅ ok | std 41.0 |
| `dc-calendar` | `empty` | ✅ ok | std 40.4, Δnormal 14.57 |
| `follow-list` | `normal` | ✅ ok | std 35.8 |
| `follow-list` | `empty` | ✅ ok | std 35.9, Δnormal 11.98 |
| `follow-list` | `error` | ✅ ok | std 36.1, Δnormal 12.28 |
| `follow-list` | `loading` | ✅ ok | std 19.8, Δnormal 8.59 |
| `follow-list` | `signed-out` | ✅ ok | std 34.4, Δnormal 14.68 |
| `game-recap` | `normal` | ✅ ok | std 32.6 |
| `game-recap` | `numbers` | ✅ ok | std 28.1, Δnormal 10.93 |
| `game-recap` | `persona` | ✅ ok | std 62.8, Δnormal 25.97 |
| `game-recap` | `photos` | ✅ ok | std 64.9, Δnormal 46.34 |
| `game-recap` | `stamps` | ✅ ok | std 41.7, Δnormal 15.79 |
| `game-recap` | `stations` | ✅ ok | std 31.9, Δnormal 12.39 |
| `impact-memory` | `normal` | ✅ ok | std 32.8 |
| `impact-memory` | `error` | ✅ ok | std 26.9, Δnormal 20.13 |
| `impact-memory` | `loading` | ✅ ok | std 17.2, Δnormal 15.26 |
| `impact-memory` | `mine-empty` | ✅ ok | std 32.2, Δnormal 3.05 |
| `invoice-titles` | `normal` | ✅ ok | std 54.7 |
| `invoice-titles` | `empty` | ✅ ok | std 55.2, Δnormal 4.58 |
| `invoice-titles` | `error` | ✅ ok | std 22.1, Δnormal 17.98 |
| `invoice-titles` | `loading` | ✅ ok | std 15.4, Δnormal 17.27 |
| `invoice-titles` | `signed-out` | ✅ ok | std 19.7, Δnormal 17.46 |
| `invoice-titles` | `unavailable` | ✅ ok | std 20.4, Δnormal 17.51 |
| `invoice-titles` | `unknown` | ✅ ok | std 24.2, Δnormal 17.73 |
| `journey-settle` | `normal` | ✅ ok | std 65.4 |
| `journey-settle` | `error` | ✅ ok | std 30.1, Δnormal 25.14 |
| `journey-settle` | `loading` | ✅ ok | std 13.3, Δnormal 25.48 |
| `journey-settle` | `missing-param` | ✅ ok | std 26.4, Δnormal 24.45 |
| `journey-settle` | `not-ended` | ✅ ok | std 17.0, Δnormal 23.46 |
| `journey-settle` | `poster-fail` | ✅ ok | std 67.9, Δnormal 50.98 |
| `journey-settle` | `poster-wait` | ✅ ok | std 67.9, Δnormal 51.01 |
| `journey-settle` | `rank` | ✅ ok | std 60.1, Δnormal 21.10 |
| `journey-settle` | `rate` | ✅ ok | std 53.9, Δnormal 12.29 |
| `journey-settle` | `rate-blocked` | ✅ ok | std 54.1, Δnormal 12.70 |
| `journey-settle` | `rate-denied` | ✅ ok | std 59.3, Δnormal 16.51 |
| `journey-settle` | `rate-failed` | ✅ ok | std 59.5, Δnormal 16.55 |
| `journey-settle` | `rated` | ✅ ok | std 56.5, Δnormal 41.18 |
| `journey-settle` | `share` | ✅ ok | std 71.0, Δnormal 52.62 |
| `journey-settle` | `signed-out` | ✅ ok | std 27.3, Δnormal 24.75 |
| `my-projects` | `normal` | ✅ ok | std 57.4 |
| `my-projects` | `activities` | ✅ ok | std 54.5, Δnormal 10.56 |
| `my-projects` | `activities-plain` | ✅ ok | std 54.5, Δnormal 10.56 |
| `my-projects` | `capped` | ✅ ok | std 57.4, Δnormal 0.15 |
| `my-projects` | `empty` | ✅ ok | std 21.8, Δnormal 24.10 |
| `my-projects` | `error` | ✅ ok | std 22.5, Δnormal 24.23 |
| `my-projects` | `loading` | ✅ ok | std 19.2, Δnormal 19.20 |
| `my-projects` | `no-permission` | ✅ ok | std 24.3, Δnormal 25.95 |
| `my-projects` | `refreshing` | ✅ ok | std 57.5, Δnormal 11.91 |
| `my-projects` | `signed-out` | ✅ ok | std 20.7, Δnormal 25.12 |
| `my-projects` | `templates` | ✅ ok | std 55.8, Δnormal 8.71 |
| `my-projects` | `tpl-denied` | ✅ ok | std 25.4, Δnormal 25.07 |
| `my-projects` | `tpl-error` | ✅ ok | std 23.1, Δnormal 24.61 |
| `my-projects` | `tpl-loading` | ✅ ok | std 18.8, Δnormal 19.85 |
| `official-inbox` | `normal` | ✅ ok | std 45.6 |
| `official-inbox` | `action-error` | ✅ ok | std 42.6, Δnormal 18.52 |
| `official-inbox` | `empty` | ✅ ok | std 24.3, Δnormal 21.79 |
| `official-inbox` | `error` | ✅ ok | std 23.7, Δnormal 21.88 |
| `official-inbox` | `loading` | ✅ ok | std 20.2, Δnormal 17.18 |
| `official-inbox` | `refreshing` | ✅ ok | std 45.6, Δnormal 22.60 |
| `official-inbox` | `signed-out` | ✅ ok | std 23.1, Δnormal 21.72 |
| `official-inbox` | `submitting` | ✅ ok | std 33.4, Δnormal 12.58 |
| `onb-location` | `normal` | ✅ ok | std 41.5 |
| `onb-location` | `loc-alert` | ✅ ok | std 29.3, Δnormal 21.70 |
| `onb-location` | `loc-allowed` | ✅ ok | std 70.1, Δnormal 47.36 |
| `onb-location` | `loc-denied` | ✅ ok | std 69.9, Δnormal 33.41 |
| `onb-location` | `loc-precise` | ✅ ok | std 36.1, Δnormal 27.49 |
| `onb-location` | `loc-reduced` | ✅ ok | std 63.3, Δnormal 36.18 |
| `orient-world` | `normal` | ✅ ok | std 60.1 |
| `p3-badge-3d` | `normal` | ✅ ok | std 61.4 |
| `p3-badge-3d` | `fallback` | ✅ ok | std 50.9, Δnormal 11.23 |
| `p3-badge-3d` | `loading` | ✅ ok | std 14.7, Δnormal 15.22 |
| `p3-badge-3d` | `missing-param` | ✅ ok | std 26.9, Δnormal 15.73 |
| `p3-badge-3d` | `reduced` | ✅ ok | std 61.4, Δnormal 0.15 |
| `play-circle` | `normal` | ✅ ok | std 53.5 |
| `play-circle` | `loading` | ✅ ok | std 19.4, Δnormal 12.83 |
| `play-circle` | `missing-param` | ✅ ok | std 30.9, Δnormal 17.62 |
| `play-sensor` | `compass` | ✅ ok | std 21.4, Δlist 10.09 |
| `play-sensor` | `denied` | ✅ ok | std 32.7, Δlist 11.51 |
| `play-sensor` | `done` | ✅ ok | std 53.1, Δlist 18.60 |
| `play-sensor` | `facedown` | ✅ ok | std 52.7, Δlist 21.72 |
| `play-sensor` | `list` | ✅ ok | std 18.4 |
| `play-sensor` | `quiet` | ✅ ok | std 63.3, Δlist 25.61 |
| `play-sensor` | `shake` | ✅ ok | std 60.9, Δlist 23.42 |
| `play-sensor` | `steps` | ✅ ok | std 52.4, Δlist 20.01 |
| `play-sensor` | `tilt` | ✅ ok | std 56.5, Δlist 26.14 |
| `poi-challenge` | `done` | ✅ ok | std 79.8, Δphoto 32.82 |
| `poi-challenge` | `error` | ✅ ok | std 24.5, Δphoto 16.67 |
| `poi-challenge` | `loading` | ✅ ok | std 4.3, Δphoto 15.08 |
| `poi-challenge` | `missing-param` | ✅ ok | std 12.1, Δphoto 15.20 |
| `poi-challenge` | `no-location` | ✅ ok | std 24.2, Δphoto 16.56 |
| `poi-challenge` | `node-offline` | ✅ ok | std 24.2, Δphoto 16.56 |
| `poi-challenge` | `offline` | ✅ ok | std 24.4, Δphoto 16.63 |
| `poi-challenge` | `offline-poi` | ✅ ok | std 24.4, Δphoto 16.64 |
| `poi-challenge` | `pending` | ✅ ok | std 24.5, Δphoto 16.69 |
| `poi-challenge` | `photo` | ✅ ok | std 31.0 |
| `poi-challenge` | `photo-account` | ✅ ok | std 24.9, Δphoto 16.20 |
| `poi-challenge` | `photo-addr` | ✅ ok | std 24.5, Δphoto 16.69 |
| `poi-challenge` | `photo-check` | ✅ ok | std 24.6, Δphoto 16.73 |
| `poi-challenge` | `photo-missing` | ✅ ok | std 24.4, Δphoto 16.64 |
| `poi-challenge` | `quiz` | ✅ ok | std 54.4, Δphoto 17.12 |
| `poi-challenge` | `repeat` | ✅ ok | std 80.1, Δphoto 33.30 |
| `poi-challenge` | `signed-out` | ✅ ok | std 24.6, Δphoto 16.65 |
| `poi-challenge` | `too-far` | ✅ ok | std 31.9, Δphoto 0.79 |
| `poi-challenge` | `too-far-block` | ✅ ok | std 24.6, Δphoto 16.70 |
| `poi-challenge` | `unconfigured` | ✅ ok | std 28.2, Δphoto 17.97 |
| `poi-challenge` | `wrong` | ✅ ok | std 54.4, Δphoto 28.04 |
| `post-compose` | `normal` | ✅ ok | std 24.8 |
| `post-compose` | `draft` | ✅ ok | std 56.2, Δnormal 24.18 |
| `post-compose` | `edit` | ✅ ok | std 28.7, Δnormal 16.55 |
| `post-compose` | `f-empty` | ✅ ok | std 20.9, Δnormal 12.87 |
| `post-compose` | `f-error` | ✅ ok | std 23.8, Δnormal 13.42 |
| `post-compose` | `f-filled` | ✅ ok | std 56.2, Δnormal 24.18 |
| `post-compose` | `f-focused` | ✅ ok | std 55.3, Δnormal 21.56 |
| `post-compose` | `f-loading` | ✅ ok | std 56.3, Δnormal 24.35 |
| `post-compose` | `failed` | ✅ ok | std 28.8, Δnormal 9.52 |
| `post-compose` | `review` | ✅ ok | std 28.8, Δnormal 9.52 |
| `post-compose` | `signed-out` | ✅ ok | std 24.5, Δnormal 23.84 |
| `post-compose` | `submitting` | ✅ ok | std 56.3, Δnormal 24.35 |
| `post-compose` | `success` | ✅ ok | std 28.7, Δnormal 9.50 |
| `post-detail` | `normal` | ✅ ok | std 55.3 |
| `post-detail` | `closed` | ✅ ok | std 11.6, Δnormal 32.22 |
| `post-detail` | `comments-empty` | ✅ ok | std 54.4, Δnormal 2.69 |
| `post-detail` | `comments-error` | ✅ ok | std 54.2, Δnormal 2.33 |
| `post-detail` | `empty` | ✅ ok | std 13.0, Δnormal 32.28 |
| `post-detail` | `error` | ✅ ok | std 23.9, Δnormal 32.95 |
| `post-detail` | `gone` | ✅ ok | std 11.2, Δnormal 32.31 |
| `post-detail` | `loading` | ✅ ok | std 5.5, Δnormal 30.71 |
| `post-detail` | `long-value` | ✅ ok | std 55.2, Δnormal 45.70 |
| `post-detail` | `missing` | ✅ ok | std 13.1, Δnormal 32.25 |
| `post-detail` | `no-media` | ✅ ok | std 33.6, Δnormal 28.89 |
| `post-detail` | `signed-out` | ✅ ok | std 38.3, Δnormal 36.87 |
| `report-detail` | `normal` | ✅ ok | std 33.8 |
| `report-detail` | `appeal-fail` | ✅ ok | std 52.0, Δnormal 25.02 |
| `report-detail` | `appeal-unknown` | ✅ ok | std 40.1, Δnormal 20.85 |
| `report-detail` | `appealing` | ✅ ok | std 34.0, Δnormal 0.34 |
| `report-detail` | `error` | ✅ ok | std 36.0, Δnormal 18.78 |
| `report-detail` | `investigating` | ✅ ok | std 31.6, Δnormal 14.37 |
| `report-detail` | `loading` | ✅ ok | std 17.8, Δnormal 13.17 |
| `report-detail` | `missing-param` | ✅ ok | std 34.9, Δnormal 17.40 |
| `report-detail` | `no-permission` | ✅ ok | std 36.4, Δnormal 18.99 |
| `report-detail` | `no-timeline` | ✅ ok | std 31.0, Δnormal 4.94 |
| `roam-record` | `normal` | ❌ BLANK | std 0.0 |
| `roam-record` | `error` | ✅ ok | std 27.8, Δnormal 21.39 |
| `roam-record` | `gone` | ✅ ok | std 51.6, Δnormal 32.79 |
| `roam-record` | `loading` | ✅ ok | std 16.6, Δnormal 20.78 |
| `roam-record` | `missing-param` | ✅ ok | std 51.2, Δnormal 32.60 |
| `roam-record` | `no-places` | ✅ ok | std 60.1, Δnormal 43.71 |
| `roam-record` | `no-rewards` | ✅ ok | std 60.7, Δnormal 43.97 |
| `roam-record` | `no-track` | ✅ ok | std 58.5, Δnormal 39.95 |
| `roam-record` | `notfound` | ✅ ok | std 51.3, Δnormal 32.65 |
| `roam-record` | `server-fact` | ✅ ok | std 34.7, Δnormal 28.07 |
| `roam-record` | `share-denied` | ✅ ok | std 34.0, Δnormal 25.69 |
| `roam-record` | `share-drawing` | ✅ ok | std 23.6, Δnormal 29.19 |
| `roam-record` | `share-fail` | ✅ ok | std 33.0, Δnormal 28.55 |
| `roam-record` | `share-no-track` | ✅ ok | std 39.4, Δnormal 30.48 |
| `roam-record` | `share-nolink` | ✅ ok | std 35.5, Δnormal 28.92 |
| `roam-record` | `share-open-error` | ✅ ok | std 52.1, Δnormal 32.96 |
| `roam-record` | `share-private` | ✅ ok | std 39.5, Δnormal 30.48 |
| `roam-record` | `share-unmade` | ✅ ok | std 25.7, Δnormal 30.14 |
| `roam-record` | `shared-loading` | ✅ ok | std 16.6, Δnormal 25.92 |
| `sc-collection` | `normal` | ✅ ok | std 55.4 |
| `sc-collection` | `district` | ✅ ok | std 51.2, Δnormal 17.62 |
| `sc-collection` | `empty` | ✅ ok | std 31.6, Δnormal 17.39 |
| `sc-collection` | `error` | ✅ ok | std 30.6, Δnormal 19.91 |
| `sc-collection` | `loading` | ✅ ok | std 20.9, Δnormal 19.93 |
| `sc-collection` | `signed-out` | ✅ ok | std 30.8, Δnormal 19.97 |
| `sc-item` | `normal` | ✅ ok | std 44.2 |
| `sc-item` | `hidden` | ✅ ok | std 50.4, Δnormal 9.93 |
| `sc-item` | `limited` | ✅ ok | std 48.0, Δnormal 13.47 |
| `sc-item` | `locked` | ✅ ok | std 16.2, Δnormal 13.77 |
| `sc-item` | `locked-hidden` | ✅ ok | std 15.2, Δnormal 13.80 |
| `set-reward` | `normal` | ✅ ok | std 68.6 |
| `set-reward` | `claim-gold` | ✅ ok | std 68.5, Δnormal 5.25 |
| `set-reward` | `claimed` | ✅ ok | std 55.8, Δnormal 46.34 |
| `set-reward` | `expired` | ✅ ok | std 57.5, Δnormal 16.51 |
| `set-reward` | `locked` | ✅ ok | std 68.9, Δnormal 8.01 |
| `set-reward` | `picked-up` | ✅ ok | std 44.7, Δnormal 42.74 |
| `set-reward` | `sold-out` | ✅ ok | std 57.8, Δnormal 16.49 |
| `stamp-set` | `normal` | ✅ ok | std 52.1 |
| `stamp-set` | `complete` | ✅ ok | std 54.6, Δnormal 4.53 |
| `stamp-set` | `complete-hidden` | ✅ ok | std 54.6, Δnormal 4.18 |
| `stamp-set` | `ended` | ✅ ok | std 56.6, Δnormal 29.98 |
| `stamp-set` | `loading` | ✅ ok | std 17.2, Δnormal 21.67 |
| `stamp-set` | `sheet-base` | ✅ ok | std 58.1, Δnormal 41.80 |
| `stamp-set` | `sheet-empty` | ✅ ok | std 55.5, Δnormal 43.97 |
| `stamp-set` | `sheet-hidden` | ✅ ok | std 24.1, Δnormal 28.26 |
| `stamp-set` | `sheet-hidden-found` | ✅ ok | std 53.3, Δnormal 0.74 |
| `stamp-set` | `sheet-merchant` | ✅ ok | std 62.4, Δnormal 44.80 |
| `stamp-set` | `signed-out` | ✅ ok | std 29.3, Δnormal 13.03 |
| `tools-goals` | `normal` | ✅ ok | std 34.4 |
| `tools-goals` | `creating` | ✅ ok | std 63.7, Δnormal 32.05 |
| `tools-goals` | `detail` | ✅ ok | std 37.3, Δnormal 13.32 |
| `tools-goals` | `empty` | ✅ ok | std 26.6, Δnormal 6.94 |
| `tools-goals` | `error` | ✅ ok | std 27.3, Δnormal 7.95 |
| `tools-goals` | `loading` | ✅ ok | std 25.1, Δnormal 6.38 |
| `tools-goals` | `pending` | ✅ ok | std 59.2, Δnormal 21.20 |
| `tools-goals` | `signed-out` | ✅ ok | std 27.0, Δnormal 7.89 |
| `topic-merchant-info` | `normal` | ✅ ok | std 86.4 |
| `topic-merchant-info` | `closed` | ✅ ok | std 88.2, Δnormal 3.89 |
| `topic-merchant-info` | `done` | ✅ ok | std 88.3, Δnormal 4.47 |
| `topic-merchant-info` | `error` | ✅ ok | std 11.9, Δnormal 61.70 |
| `topic-merchant-info` | `loading` | ✅ ok | std 12.2, Δnormal 60.03 |
| `topic-merchant-info` | `missing-param` | ✅ ok | std 12.9, Δnormal 61.68 |
| `topic-merchant-info` | `no-permission` | ✅ ok | std 17.7, Δnormal 60.85 |
| `topic-merchant-info` | `rejected` | ✅ ok | std 86.9, Δnormal 11.45 |
| `topic-merchant-info` | `signed-out` | ✅ ok | std 12.9, Δnormal 61.80 |
| `topic-preview` | `normal` | ✅ ok | std 68.8 |
| `topic-preview` | `error` | ✅ ok | std 16.0, Δnormal 44.17 |
| `topic-preview` | `loading` | ✅ ok | std 7.9, Δnormal 42.24 |
| `topic-preview` | `missing-param` | ✅ ok | std 13.9, Δnormal 44.32 |

</details>
