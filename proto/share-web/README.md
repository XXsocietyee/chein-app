# share-web · the page behind a shared link (server templates)

People without the app who open a shared link see one of these pages. They are plain HTML + CSS: no script, no web
fonts, no outside requests except the pictures. Each file is about 5 KB without the pictures (limit 60 KB). Drawing: `handoff/u3b/share-web.html`.
The prototype page `share-web` (`proto/pages/zzzzzz-u3/share-web.js`) shows these same files with sample values.

| File | Serves | Indexed |
|---|---|---|
| `theme.html` | `/t/<id>`, a published public theme | yes |
| `team.html` | `/j/<code>`, a team invite (open or full) | `noindex` |
| `expired.html` | every link that cannot be shown: expired, withdrawn, private, unknown, deleted team | `noindex` |

## How to fill them
Placeholders use the Mustache syntax (any Mustache library works):
`{{name}}` prints the value **HTML-escaped** (also inside attributes), `{{#name}}…{{/name}}` shows the block when the value is set
(and repeats it for each item of a list), `{{^name}}…{{/name}}` shows it when the value is missing, empty or false.
URLs may only be `https://…` or the literal `#wx`; never print anything else into an `href` or `src`.

**Inside WeChat** (user agent contains `MicroMessenger`) every link that would leave the page (`open_url`, `join_url`,
`download_url`, `app_open_url`) is printed as `#wx`. That opens the hint 右上角 → 在浏览器打开 already in each file, with CSS only (`:target`).

## Placeholders

### All pages
| Placeholder | Type | Source | When missing |
|---|---|---|---|
| `lang` | `zh-Hans` or `en` | `Accept-Language`: any `zh*` → `zh-Hans`, else `en` | `zh-Hans` |
| `download_url` | URL | the app's App Store page (fixed) | never missing; `#wx` in WeChat |

### theme.html
| Placeholder | Type | Source | When missing |
|---|---|---|---|
| `page_url` | URL | absolute address of this page, `https://<host>/t/<id>` | never missing |
| `theme_title` | text, ≤ 60 characters | the theme's title as its author wrote it | do not render this page: serve `expired.html` |
| `theme_meta` | text | built by the server from the theme: city · stops · distance · duration, joined with ` · ` (see below) | leave out the parts you do not have; nothing at all → the line is dropped |
| `cover_url` | URL, ≥ 1200 px wide | the theme's cover picture (also `og:image`) | block dropped: black page, no `og:image` |
| `open_url` | URL | universal link that opens this theme in the app | never missing; `#wx` in WeChat |

`theme_meta` parts: `上海 · 6 站 · 3.2 公里 · 约 4 小时` / `Shanghai · 6 stops · 3.2 km · about 4 h`. Distance with one decimal,
duration rounded to the half hour. **Never a price, a date or a place to meet** (a printed price could be out of date).

### team.html
| Placeholder | Type | Source | When missing |
|---|---|---|---|
| `inviter_first_name` | text, ≤ 8 characters | the inviter's first name or nickname, cut to 8 characters. Never a full name, phone number or account id | `朋友` / `A friend` |
| `theme_title` | text | title of the team's theme | do not render: serve `expired.html` |
| `start_time` | text | the team's start in the city's time zone: `周六 14:00` / `Sat 14:00` this week, `12月26日 14:00` / `Dec 26, 14:00` later | block (and its ` · `) dropped |
| `members` | list, 0–3 items | people already in the team, inviter first, never the person opening the link. Only these two fields: | empty list: only the 你 seat shows |
| `members[].photo_url` | URL | the member's profile picture | `initial` is shown instead |
| `members[].initial` | one character | first character of that member's first name | empty grey circle |
| `is_full` | true / false | the team has no free place | false |
| `join_url` | URL | universal link that opens this invite in the app and asks to join | never missing; `#wx` in WeChat |
| `open_url` | URL | universal link to the theme in the app (used when the team is full) | never missing; `#wx` in WeChat |
| `cover_url` | URL | the **theme's** cover picture, also `og:image`. Never a member's photo, never a map | block dropped |

Never print where the team starts, who else is in it beyond these three pictures, phone numbers, or anything from inside the game.

### expired.html
| Placeholder | Type | Source | When missing |
|---|---|---|---|
| `app_open_url` | URL | universal link to the app's home | never missing; `#wx` in WeChat |

Expired, withdrawn, private, unknown and deleted links must be impossible to tell apart: same file, same values, same HTTP
status (`404`), same headers and no extra delay for any of them. The page names nobody and shows no pictures (the grey seats are
empty on purpose), so it is the same for a theme link and a team link.

## Headers
- `team.html`, `expired.html`: also send `X-Robots-Tag: noindex, nofollow` and `Cache-Control: no-store`.
- `theme.html`: may be cached briefly (`Cache-Control: public, max-age=300`); a withdrawn theme must switch to `expired.html` within that time.
- `Content-Type: text/html; charset=utf-8` for all.

## Fixed copy, zh-Hans → en
Print the English column when `lang` is `en`. Words in the files are exactly as drawn.

| zh-Hans | en |
|---|---|
| 在城瘾里打开 | Open in Chein |
| 下载城瘾 | Get Chein |
| 加入小队 | Join the team |
| `{{inviter_first_name}}`叫你一起走 | `{{inviter_first_name}}` wants you to come along |
| 这个小队满了 | This team is full |
| 你 (empty seat) | You |
| 这个邀请过期了 | This invite has expired |
| 请对方再发一个 | Ask them to send a new one |
| 打开城瘾 | Open Chein |
| 右上角 → 在浏览器打开 | Tap ⋯ at the top right → Open in Browser |
| 在浏览器打开 (label of the hint) | Open in Browser |
| 知道了 | Got it |
| 城瘾 (site name, page title) | Chein |

## What the files already handle
Dark in a light-mode browser too (`color-scheme: dark`, explicit black background), 320 px wide, 200 % text (sizes in `rem`, the page
scrolls instead of clipping), no JavaScript, Reduce Motion (the pulsing 你 seat stops), desktop from 760 px (picture left, text right).
