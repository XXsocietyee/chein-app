# 老城记忆 API

Spec only. The prototype at `impact-memory` is the client. Do not treat this file as a live server.

City is Shanghai in the prototype. Coordinates are WGS84. Years are integers. Copy on the client stays Chinese; this document is the contract.

## What a find is

A player stands at an old building, photographs the year on the plaque or cornerstone, and sends a year guess with the building name and a location. Other players confirm or dispute that year. The map draws the building only after two different players agree on the same year.

The client shows three buckets:

- 你发现的建筑 — finds the signed-in player submitted
- 等待你确认 — other players' finds near the player that still need a vote
- 城市地图 — confirmed finds, plus the player's own pending and disputed dots

Photos of faces and plates are masked before storage. A find stores the year read from the photo, the building name, and an approximate point. It does not store the player's track, arrival time, or account id on the public map.

## Status

| status | meaning | on the map |
|---|---|---|
| `pending` | Submitted. Fewer than two players agree, or a dispute has not yet outnumbered the agrees. | Author's dot only, drawn as 待确认. Hidden from other players' map layer. |
| `confirmed` | At least two distinct players agree on this year, and agrees outnumber disputes. | Public dot. |
| `disputed` | At least one dispute, and disputes are greater than or equal to agrees. | Author's dot only, labeled 有争议. Hidden from the public layer until it returns to `confirmed`. |
| `rejected` | A moderator removed it. | Hidden. Author can see it on their list. |
| `withdrawn` | The author withdrew it. | Hidden. A year that other players had already confirmed stays on the map without this author's name. |

Agreement rule, applied after every confirm, dispute, or withdraw:

- `confirmed` when `confirmCount >= 2` and `confirmCount > disputeCount`
- `disputed` when `disputeCount >= 1` and `disputeCount >= confirmCount`
- otherwise `pending`, unless a moderator set `rejected` or the author set `withdrawn`

The author's own photo counts as the first agree. One other player confirming is enough to reach `confirmed`.

## Objects

```json
{
  "id": "find_8f2a",
  "city": "shanghai",
  "buildingName": "和平饭店",
  "year": 1929,
  "status": "confirmed",
  "location": { "lat": 31.2397, "lng": 121.4908, "label": "外滩源一带" },
  "photo": { "url": "https://cdn.example/memory/find_8f2a.jpg", "width": 1600, "height": 1200 },
  "author": { "id": "user_1", "attribution": "nickname", "displayName": "探索者" },
  "confirmCount": 4,
  "disputeCount": 0,
  "mine": true,
  "myVote": null,
  "createdAt": "2026-12-10T07:42:00Z",
  "updatedAt": "2026-12-10T09:10:00Z"
}
```

`myVote` is `null`, `"confirm"`, or `"dispute"`. `attribution` is `"nickname"` or `"anonymous"`. Anonymous authors still have an id on the server; the public payload sends `displayName: null`.

`mine` is true only for the signed-in author. Other clients receive the same object with `mine: false` and, while status is `pending` or `disputed`, they do not receive it from the map endpoint.

## Errors

Every error body:

```json
{ "error": { "code": "year_out_of_range", "message": "年份要在 1800 到今年之间" } }
```

| HTTP | code | when |
|---|---|---|
| 401 | `unauthorized` | Missing or expired session. |
| 403 | `forbidden` | Voting on your own find, or withdrawing someone else's. |
| 404 | `not_found` | Unknown find id, or a non-public find requested by someone who cannot see it. |
| 409 | `already_voted` | This player already confirmed or disputed this find. |
| 409 | `conflict` | A second find from the same player for the same building and year. |
| 422 | `name_required` | Building name is empty. |
| 422 | `year_out_of_range` | Year is outside 1800…current calendar year. |
| 422 | `photo_required` | No photo. |
| 422 | `location_required` | No lat/lng, or the point is outside the city bounds. |
| 422 | `photo_rejected` | Photo failed the face/plate mask or was not an image. |
| 429 | `rate_limited` | Too many submits or votes. `Retry-After` is set. |

## GET /v1/memory/finds

The player's list, and the "waiting for you" list.

Query:

| param | |
|---|---|
| `mine` | `1` (default) returns finds the caller authored, including `pending`, `disputed`, `rejected`, `withdrawn`. `0` returns other players' `pending` finds the caller may vote on. |
| `status` | Optional filter: `pending`, `confirmed`, `disputed`, `rejected`, `withdrawn`. |
| `cursor` | Opaque. Omit for the first page. |
| `limit` | Default 20, max 50. |

```json
{
  "finds": [ { "id": "find_8f2a", "buildingName": "和平饭店", "year": 1929, "status": "confirmed", "confirmCount": 4, "disputeCount": 0, "mine": true, "photo": { "url": "https://cdn.example/memory/find_8f2a.jpg" }, "createdAt": "2026-12-10T07:42:00Z" } ],
  "nextCursor": null
}
```

The prototype's empty and `mine-empty` states are this call with `mine=1` and an empty `finds` array. `pending-review` is the caller's 百老汇大厦-style row still `pending`. `confirmed` and `disputed` are the same list with those statuses on the caller's rows.

## GET /v1/memory/finds/{id}

One find, if the caller may see it. Authors can read their own row in any status. Everyone else can read `confirmed` rows, and `pending` rows they are allowed to vote on. Otherwise 404.

Response is the object above.

## GET /v1/memory/map

Public layer plus the caller's own dots.

Query:

| param | |
|---|---|
| `city` | Required. Prototype uses `shanghai`. |
| `bbox` | Optional `minLng,minLat,maxLng,maxLat`. |
| `era` | Optional. `all` (default), `before-1900`, `1900-1929`, `after-1929`. Matches the client's 全部 / 1900 前 / 1900–1929 / 1930 后. |

```json
{
  "city": "shanghai",
  "counts": { "confirmed": 3482, "players": 1206, "mineConfirmed": 10, "minePending": 1, "mineDisputed": 1 },
  "finds": [
    { "id": "find_8f2a", "buildingName": "和平饭店", "year": 1929, "status": "confirmed", "location": { "lat": 31.2397, "lng": 121.4908 }, "confirmCount": 4, "mine": true }
  ]
}
```

Public rows omit `photo` on this call. The client loads the photo from `GET /v1/memory/finds/{id}` when a dot or card opens. The caller's `pending` and `disputed` rows are included so their dots can render. Other players' non-confirmed rows are not.

## POST /v1/memory/finds

Submit a find. `multipart/form-data`.

| field | |
|---|---|
| `photo` | Image file. Required. |
| `buildingName` | Required, trimmed, 1–40 characters. |
| `year` | Required integer, 1800 through the current year. |
| `lat`, `lng` | Required. The client sends the fix it had when the photo was taken. |
| `label` | Optional human label, such as `外滩源一带`. |
| `city` | Optional, default `shanghai`. |

201:

```json
{
  "find": {
    "id": "find_new",
    "buildingName": "圆明园路 33 号",
    "year": 1928,
    "status": "pending",
    "confirmCount": 1,
    "disputeCount": 0,
    "mine": true,
    "myVote": "confirm",
    "location": { "lat": 31.2412, "lng": 121.4895, "label": "外滩源一带" },
    "photo": { "url": "https://cdn.example/memory/find_new.jpg" },
    "createdAt": "2026-12-17T02:00:00Z"
  }
}
```

The client toasts 已提交，等待其他玩家确认 and closes the sheet. Empty name is 422 `name_required` (client toast 写上建筑名字). A year outside 1800…current year is 422 `year_out_of_range`.

## POST /v1/memory/finds/{id}/confirm

The caller agrees the year is right. No body.

200 returns the updated find. The client sets the chip to 已确认 and toasts 已确认这个年份.

403 `forbidden` when the caller is the author. 409 `already_voted` when `myVote` is already set. 404 when the find is not votable.

## POST /v1/memory/finds/{id}/dispute

The caller says the year is wrong.

```json
{ "note": "门牌上是 1934" }
```

`note` is optional, max 80 characters. 200 returns the updated find. The client sets the chip to 有争议 and toasts 已标为有争议.

Same 403 / 409 / 404 rules as confirm. A player cannot switch a vote in v1; that is `already_voted`.

## DELETE /v1/memory/me/contributions

Withdraw every find the caller authored. No body.

200:

```json
{ "withdrawn": 12, "keptOnMap": 10 }
```

`withdrawn` is how many author rows flipped to `withdrawn`. `keptOnMap` is how many of those years stay public because other players had already confirmed them; those rows lose this player's name. The client toasts 已撤回，地图会在几分钟内更新.

401 when signed out. There is no partial withdraw in v1.

## PATCH /v1/memory/me/attribution

How the caller's name appears on finds they submit from now on. Existing public rows keep the attribution they were confirmed with.

```json
{ "attribution": "anonymous" }
```

`attribution` is `nickname` or `anonymous`. 200:

```json
{ "attribution": "anonymous" }
```

The client toasts 署名：探索者 or 之后的贡献将匿名显示.

## Client states

| prototype state | server |
|---|---|
| `normal` | `GET /finds?mine=1` and `GET /finds?mine=0` and `GET /map` all succeed. |
| `empty`, `mine-empty` | `mine=1` returns `finds: []`. The map may still have public dots. |
| `loading` | Requests in flight. |
| `error` | Any of those calls returned 5xx or failed to parse. |
| `offline` | No network. Client shows the last successful `mine=1` list and says so. |
| `signed-out` | 401. |
| `pending-review` | The caller's list contains a `pending` row. |
| `confirmed` | The caller's list contains a `confirmed` row that just received another agree. |
| `disputed` | The caller's list contains a `disputed` row. |
