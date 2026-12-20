# Parity 1220 · 推荐主题 + 主题详情 (qa/parity-1219)

Spec: `handoff/NATIVE-HTML-PARITY-1220.md` (origin/native/launch-1217). References: `handoff/parity-ref-1220/topic-list.png`,
`topic-detail.png` (402×874). Prototype source: origin/proto/integrated-1218 `proto/pages/home-search/zzz-a1-1219f.js`
(topic-list), `proto/pages/topic-template/zzz-r2-1219f-a.js` + `ticketing-a/00-r2-1219f.js` (topic-detail, R2 kit).

Shared kit (CheinDesign `CheinPaper.swift`): `CheinPaper` 朱印 tokens (`--r2-paper` #15110D, `--r2-card` #231D17, ink
#F2EBDF / #B3A797 / #9A8E7F, seal #B8281F, stamp paper #F5F0E6), `CheinPaperStamp` (paper border + perforated edge mask + drop
shadow), `CheinPaperSeal` (vermilion square, inner rule, serif glyph; dashed outline when not stamped), `Font.cheinSerif`
(bundled Noto Serif SC Bold, Dynamic Type), `CheinDockButtonStyle` (52 pt cream capsule / glass circle).

System parts unchanged: navigation push / back / edge swipe, large title, toolbar glass buttons, sheets, menus.

## 推荐主题 (L02 `L02TopicList`)

| Element (reference) | Native | Status |
|---|---|---|
| ‹ back, glass 🔍 and map | system back + existing toolbar glass circles | present, same order |
| Large title 推荐主题 | system large title | present |
| 上海 · 6 个主题 | `城市 · N 个主题` 15 pt ink2, 20 pt side (count once every live page is in) | present |
| Chips 全部 / 自由探索 / 城市剧情 / 玩法 | 34 pt capsules, 14 pt sides, 8 pt gap; selected cream on ink | present |
| Rows: 76×92 stamp, title 17 semibold, sub 15 ink2, tag 15 + 区 13 ink2, price 15 semibold | `topicRow` (16 pt gap, 12/20 padding) | present |
| Hairline from the text column to 20 pt short of the edge | 0.5 pt `CheinPaper.line`, leading 112 pt | present |
| Ground #15110D | `CheinPaper.ground` | same token |

## 主题详情 (L17 `L17TopicDetail`)

| Element (reference) | Native | Status |
|---|---|---|
| ‹ and ⋯ glass circles | existing bar | present |
| Stamp cover (5:4, 9 pt paper, perforated) | `CheinPaperStamp`, 20 + 6 pt sides | present |
| 年 seal 54 pt, −7°, over the lower-right corner | `CheinPaperSeal(topicSeal, size: 54, angle: -7)` offset 6 / 18 | present (live: first character of the title) |
| 上海 · 城市定向 kicker 13 semibold ink2 | `topic.city · topic.type` | present |
| Serif title 32 | `Font.cheinSerif(32)` | present |
| Subtitle 15 ink2 | `topic.subtitle` | present |
| 24 pt avatar + 城瘾官方, ★★★★★ 4.8 | publisher button + 5 stars + rating | present |
| 6站 / 3.2公里 / 4+小时 with 站点 / 全程 / 时长 | 3 equal columns, 28 pt bold value + 15 pt unit, 13 pt label | present (全程 is sample-only: the live contract has no distance) |
| 沿途印章 22 bold + 0/6 | section header + stamped / total | present |
| 6 stop seals 40 pt with names 11 pt | `CheinPaperSeal` per stop, dashed until stamped, tap → 路线 | present (live: first character of the stop name) |
| Docked ♡ glass + ¥39 · 购买 capsule | `dock(bottom:)` over a fade into the ground | present (live priced topics keep 查看场次: v1 takes no payment) |
| Status (已购 / 售罄 / 截止 / 未登录) | dot + word line with trailing 票夹 / 登录 | present |

## Side-by-side

Native shots: pending capture from the coordinator's simulator (TEST, sample state `normal`); this worker may not run a
simulator. `#Preview("topic-list · parity 1220")` and `#Preview("topic-detail · parity 1220")` render the same states.
