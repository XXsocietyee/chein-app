# Translation guide — Chein (城瘾)

Read by Xcode 27's translation agents and by everyone who writes or reviews strings. The source language is Simplified Chinese (zh-Hans); the app ships in zh-Hans and English (en).

## Audience and tone

- **Players:** people who walk a city for fun, alone, with friends or in clubs.
- **Voice:** warm, playful and short. Like a friend who knows the city, never like a manual.
- **Story lines:** literary, but plain enough to read while walking.
- **Buttons:** verbs, 1–3 words, with sentence case only on the first word ("Start route", "Check in").

## Glossary

| 中文 | English | Notes |
| --- | --- | --- |
| 城瘾 | Chein | Product name; never translated |
| 主题 | theme | A playable story route; never "topic" |
| 章节 / 章 | chapter | 「第 2 章」 → "Chapter 2" |
| 站 / 关卡 | stop | One place on a route |
| 路线 | route | |
| 漫游 | roam | Free walking mode; "Roam" as a tab |
| 据点 | spot | Never stronghold, base or hub |
| 活动 | event | Never activity |
| 印章 / 邮票 | stamp | Never seal |
| 藏品 | collectible | |
| 战报 | recap | |
| 结算 | results | "Results in"; a button that writes = "Finalize run"; 待核算 = pending |
| 成长 | growth | |
| 登录 | sign in | Never log in |
| 本局 / 对局 | run | Never round or game |
| 街区 | block | 街区名 = "Area names"; 区 = district; onboarding keeps neighborhood |
| 足迹 | footprint | The walk itself = roam |
| 站牌 | stop sign | |
| 免打扰 | Do Not Disturb | |
| 夜行安全 | Night safety | |
| 隐私政策 / 隐私保护指引 | Privacy Policy / Privacy Guidelines | |
| 自由探索 | Free explore | |
| 城市定向 | City Orienteering | Game name |
| 迷雾 / 城市迷雾 | City Fog | Game name, capitalized |
| 城市大富翁 | City Monopoly | Game name, capitalised |
| 俱乐部 | club | |
| 主理人 | host | Club owner |
| 主办方 | organizer | |
| 广场 | Square | The social feed tab |
| 频道 | channel | |
| 票夹 | ticket wallet | |
| 声望 | reputation | |
| 地契 | deed | City Monopoly |
| 背包 | backpack | |
| 同伴 | companion | |
| 徽章 / 勋章 | badge | |
| 打卡 | check in | Verb; noun "check-in" |
| 签到 | sign in for the day | Daily sign-in, not account sign-in |
| 玩法 | game | A mini-game inside a stop; 玩法说明 = "How to play" |
| 模板 | template | |
| 通行证 | pass | |
| 护照 | passport | |
| 星尘 / 纸本 / 末世 / 城市 | Stardust / Paper / Wasteland / City | Look names |
| 圣诞寻树 | Christmas Tree Hunt | Seasonal topic |

## Never translate

Chein, user names, club names, place names written by players, invite and coupon codes, and anything a code comment marks "do not translate".

## Formats (follow the app's chosen language, not the phone's region)

- **Dates:** 「12月5日 19:30」 → "Dec 5, 7:30 PM". Relative: 「3 分钟前」 → "3 min ago".
- **Counts:** use plural variations. 「3 人」 → "3 players", "1 player". 「共 4 个」 → "4 in total".
- **Ordinals:** 「第 1 名」 → "1st place". 「第 1 个，共 4 个」 (VoiceOver) → "1 of 4".
- **Distances:** 「1.2 公里」 → "1.2 km"; 「350 米」 → "350 m".
- **Money:** ¥ in both languages, with yuan format from the mini-program (¥9.9).
- **Quotes:** 「」 → “ ”. Full-width punctuation becomes ASCII with one space after.
- **Ranges:** 「3–5 人」 → "3–5 players".
- **Levels:** 「Lv3」 stays "Lv 3".

## Length

- English is often 1.5–2× longer than Chinese. Shorten rather than truncate: "Start" beats "Start the route now".
- Tab labels: at most 10 characters.
- Button labels: at most 18 characters.

## Placeholders

Keep every `%@`, `%lld`, `%1$@` and the interpolation order needed by English grammar. Never drop a placeholder.

## Wordplay and character riddles

If a line depends on Chinese characters (字谜, 谐音), write an English-adapted line with the same answer logic. Mark it `needs_review` in the comment rather than translating literally.
