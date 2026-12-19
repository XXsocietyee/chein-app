# 活动导演台 only — copy the mini-program exactly (owner 2026-12-17)

Owner: "There have been too many changes. Much of the existing club HTML is already set and doesn't need modification.
The director's console still differs from the mini-program — fix that. Follow the existing HTML for the other parts."

Scope: ONLY the prototype page `club-director` (grep `club-director` in proto/pages). Touch NO other page, no shared
CSS that changes other pages, no refactors. Earlier club rebuild work was reverted on purpose — don't bring it back.

The real 导演台 in the mini-program is NOT a separate page: it lives inside `pages/club/topic-detail/index`
(`/Users/fanning/chengyin-promo/chengyinhub-xcx/pages/club/topic-detail/index.{wxml,wxss,js}`, section from the comment
"── 导演台 ──" at wxml line ~154: the ten cards merged from the deleted game-director page, its own loading / error /
empty states, and the "导演台已结束 = 复盘整页态" ended state at line ~92), plus the sheets it opens and the
`components/cy/*` it uses. Read the unit tests named club-director-* / club-game-director-* / x-design1-d12-director in
`tests/unit/` for the exact behaviour.
Screenshots: `proto/refs/F56-club-topic-detail-running.jpg` and the club topic-detail shots on branch
`proto/xcx-shots` (`git fetch origin proto/xcx-shots && git checkout origin/proto/xcx-shots -- proto/refs/xcx`, read
INDEX.md, don't commit them).

Make `club-director` show exactly that: same cards, order, copy, controls, sheets and states (running, ended/复盘,
loading, error, empty), reached the same way (from the club's topic in progress). Keep page id and the review panel
entry; set its 00-review-status note to '按小程序还原：topic-detail 导演台'. Rules: white primary pills on dark pages,
no UI sounds, no CDN, English only via proto/i18n.js. Verify with node syntax checks, `python3 build_manifest.py`, and the
iOS simulator 2337B386-AC5F-4417-B8B8-012A8DB888BD side by side with F56. /Volumes/iOS_Dev_Drive is not mounted.
Commit on this branch (don't push), report in handoff/LANE-DIRECTOR-REPORT.md (states covered, gaps).
