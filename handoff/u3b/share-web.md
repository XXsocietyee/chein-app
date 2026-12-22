# The web page behind a shared link (share-web)
Drawing: `share-web.html`. For people without the app. The server renders these pages later (same place as the event page, draft server PR), so your result is
**plain HTML + CSS that the backend can take over**, plus the prototype page. No native part.
- Three kinds: theme `/t/<id>`, team `/j/<code>`, expired or withdrawn. File per kind under `proto/share-web/` (self-contained, no script needed to read it, ≤ 60 KB without the
  picture) and one prototype page `share-web` with states theme, team, team-full, expired, not-found, english, wide (desktop, 960 pt).
- One picture, one title, one line, one white button. 在城瘾里打开 / 加入小队; below it 下载城瘾. Inside WeChat the button opens a short picture hint 右上角 → 在浏览器打开.
- Team page: up to three pictures and the empty place 你. First names only, no start place, no phone numbers, no list of members. `noindex` on team and expired pages.
- Title, description and picture tags for link previews (og:title, og:description, og:image); team links use a neutral picture, not faces.
- Works at 320 pt wide, with large text, without JavaScript, in light mode of the browser too (page stays dark), and prints no price that could be old.
